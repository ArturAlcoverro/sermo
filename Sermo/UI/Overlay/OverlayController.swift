import AppKit
import SwiftUI

@MainActor
final class OverlayModel: ObservableObject {
    @Published var presented = false
    @Published var elapsed: Int?
    @Published var appearance = OverlayAppearance()
    @Published var layout = OverlayLayout(position: .top, notch: .zero)
    var canCancelUpload = false
    var boundsChanged: (() -> Void)?
    var islandFrame: CGRect = .zero
    var controlsFrame: CGRect = .zero {
        didSet { if controlsFrame != oldValue { boundsChanged?() } }
    }

    static func notchSize(of screen: NSScreen) -> CGSize {
        let height = screen.safeAreaInsets.top
        guard height > 0, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea else {
            return .zero
        }
        return CGSize(width: screen.frame.width - left.width - right.width, height: height)
    }
}

/// Panel sin foco. Al cambiar una opción se actualiza la misma ventana, sin interrumpir el dictado.
@MainActor
final class OverlayController {
    var actions = OverlayActions()
    let model = OverlayModel()
    private let state: AppState
    private var panel: NSPanel?
    private var screenID: CGDirectDisplayID?
    private var wantsPresentation = false
    private var orderOutWorkItem: DispatchWorkItem?
    private var mouseMonitors: [Any] = []
    private var screenObserver: NSObjectProtocol?

    init(state: AppState? = nil) {
        self.state = state ?? .shared
        model.boundsChanged = { [weak self] in self?.updateMouseHitTesting() }
    }

    func apply(_ appearance: OverlayAppearance) {
        guard model.appearance != appearance else { return }
        model.appearance = appearance
        if wantsPresentation { refresh() }
    }

    func show() {
        if !wantsPresentation { screenID = nil }
        wantsPresentation = true
        refresh()
    }

    private func refresh() {
        guard wantsPresentation, model.appearance.isVisible(in: state.phase) else {
            withdraw(animated: false)
            return
        }

        orderOutWorkItem?.cancel()
        let panel = self.panel ?? makePanel()
        self.panel = panel
        position(panel)
        if !panel.isVisible { panel.orderFrontRegardless() }
        startTracking()
        updateMouseHitTesting()
        guard !model.presented else { return }
        // SwiftUI necesita el tamaño inicial ya en pantalla antes de animar la apertura.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.wantsPresentation, self.model.appearance.isVisible(in: self.state.phase) else { return }
            withAnimation(OverlayLayout.presentAnimation) { self.model.presented = true }
            self.updateMouseHitTesting()
        }
    }

    func hide() {
        wantsPresentation = false
        screenID = nil
        withdraw(animated: true)
    }

    private func withdraw(animated: Bool) {
        orderOutWorkItem?.cancel()
        guard let panel, panel.isVisible else { return }
        panel.ignoresMouseEvents = true
        stopTracking()
        withAnimation(animated ? OverlayLayout.dismissAnimation : nil) { model.presented = false }
        guard animated else {
            panel.orderOut(nil)
            return
        }
        let item = DispatchWorkItem { [weak self] in
            guard let self, !self.model.presented else { return }
            panel.orderOut(nil)
        }
        orderOutWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: item)
    }

    private func makePanel() -> NSPanel {
        let size = model.layout.panelSize
        let panel = OverlayPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.acceptsMouseMovedEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false

        let view = OverlayView(state: state, model: model, actions: OverlayActions(
            togglePause: { [weak self] in self?.actions.togglePause() },
            cancel: { [weak self] in self?.actions.cancel() },
            finish: { [weak self] in self?.actions.finish() }
        ))
        let host = FirstMouseHostingView(rootView: view)
        host.sizingOptions = []
        host.frame = NSRect(origin: .zero, size: size)
        panel.contentView = host
        return panel
    }

    private func position(_ panel: NSPanel) {
        let screens = NSScreen.screens
        // Al pasar de grabación a transcripción mantenemos la pantalla inicial.
        let mouse = NSEvent.mouseLocation
        guard let screen = screens.first(where: { $0.displayID == screenID })
            ?? screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        screenID = screen.displayID
        let notch = OverlayModel.notchSize(of: screen)
        let position = model.appearance.position.resolved(notch: notch)
        let width = position == .notch ? screen.frame.width : screen.visibleFrame.width
        let layout = OverlayLayout(position: position, notch: notch, screenWidth: width)
        if model.layout != layout { model.layout = layout }
        let frame = layout.panelFrame(in: screen.frame, visible: screen.visibleFrame)
        if panel.frame != frame {
            panel.ignoresMouseEvents = true
            panel.setFrame(frame, display: true)
        }
    }

    private func startTracking() {
        guard screenObserver == nil else { return }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        let events: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: events, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.updateMouseHitTesting() }
        }) {
            mouseMonitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: events, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.updateMouseHitTesting() }
            return event
        }) {
            mouseMonitors.append(local)
        }
    }

    private func stopTracking() {
        mouseMonitors.forEach(NSEvent.removeMonitor)
        mouseMonitors.removeAll()
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        screenObserver = nil
    }

    /// Solo los controles visibles capturan clics. El resto del panel deja pasar el ratón.
    private func updateMouseHitTesting() {
        guard let panel else { return }
        let buttons = OverlayLayout.mouseRect(model.controlsFrame, in: panel.frame)
        let controls = model.appearance.showsControls
            && (state.phase == .recording || (state.phase == .transcribing && model.canCancelUpload))
        let inside = model.presented && controls && buttons.contains(NSEvent.mouseLocation)
        if panel.ignoresMouseEvents == inside { panel.ignoresMouseEvents = !inside }
    }
}

private extension NSScreen {
    var displayID: CGDirectDisplayID? { (deviceDescription[.init("NSScreenNumber")] as? NSNumber)?.uint32Value }
}

/// Evita que macOS aparte el panel de la muesca para dejar sitio a la barra de menús.
private final class OverlayPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

private final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
