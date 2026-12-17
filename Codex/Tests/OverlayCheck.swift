import AppKit
import SwiftUI

/// Verifica la geometría del panel con texto y niveles de prueba, sin capturar audio.
@main
struct OverlayCheck {
    private static let notch = CGSize(width: 190, height: 32)
    private static let screen = CGRect(x: -1512, y: 120, width: 1512, height: 982)
    private static let visible = CGRect(x: -1500, y: 196, width: 1410, height: 868)

    static func checkPreferences() {
        let suite = "es.sermo.appearance.tests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let initial = OverlayAppearance(showsResult: false)
        precondition(OverlayAppearance.load(from: defaults) == initial)
        defaults.set(false, forKey: PrefKey.preview)
        defaults.set(false, forKey: PrefKey.showResult)
        defaults.set("desconocida", forKey: "overlayPosition")
        precondition(OverlayAppearance.load(from: defaults) == initial.using(.compact))
        for position in OverlayPosition.allCases {
            for mask in 0..<128 {
                func on(_ bit: Int) -> Bool { mask & (1 << bit) != 0 }
                let appearance = OverlayAppearance(
                    position: position, isEnabled: on(6), showsWave: on(0), showsDot: on(1),
                    showsTimer: on(2), showsControls: on(3), showsPreview: on(4), showsResult: on(5))
                appearance.save(to: defaults)
                let read = OverlayAppearance.load(from: defaults)
                precondition(read == appearance)
                precondition(read.isVisible(in: .recording) == (on(6) && (mask & 31 != 0)))
                precondition(read.isVisible(in: .transcribing) == read.isVisible(in: .recording))
                precondition(read.isVisible(in: .correcting) == read.isVisible(in: .recording))
                precondition(read.isVisible(in: .done(pasted: true)) == (on(6) && on(5)))
                precondition(read.isVisible(in: .failed("Aviso")) == (on(6) && (mask & 63 != 0)))
                precondition(read.previewsAudio == (on(6) && on(4)))
                precondition(!read.isVisible(in: .idle))
                for preset in OverlayAppearance.Preset.allCases {
                    let changed = read.using(preset)
                    precondition(changed.preset == preset && changed.position == position && changed.isEnabled == on(6))
                    precondition(changed.showsResult == read.showsResult)
                }
            }
        }
        print("✓ 896 combinaciones guardadas y recuperadas. Compatibilidad con los ajustes anteriores.")
    }

    static func checkLayout() {
        let external = OverlayLayout(position: .notch, notch: .zero)
        precondition(external.position == .top && !external.integrated)
        for position in OverlayPosition.allCases {
            for camera in [notch, .zero, CGSize(width: 250, height: 38)] {
                let layout = OverlayLayout(position: position, notch: camera)
                let rect = layout.panelFrame(in: screen, visible: visible)
                let area = layout.integrated ? screen : visible
                precondition(area.contains(rect))
                let anchor = layout.position.anchor
                if anchor.x == 0 { precondition(rect.minX == area.minX) }
                if anchor.x == 0.5 { precondition(rect.midX == area.midX) }
                if anchor.x == 1 { precondition(rect.maxX == area.maxX) }
                if anchor.y == 0 { precondition(rect.maxY == area.maxY) }
                if anchor.y == 1 { precondition(rect.minY == area.minY) }
            }
        }
        let heights = (0...100).map { OverlayLayout.barHeight(Float($0) / 100, maxHeight: 24) }
        precondition(heights.first == 3 && heights.last == 24 && heights[65] > 16)
        precondition(heights == heights.sorted())
        print("✓ Anclajes en monitores con y sin muesca, Dock lateral, origen negativo y respuesta de la onda.")
    }

    /// Comprueba la tinta visible del reloj y el contraste del indicador en un panel sin foco.
    static func checkPixels(_ bitmap: NSBitmapImageRep, in frame: CGRect, clock: Bool) {
        let scale = CGFloat(bitmap.pixelsWide) / bitmap.size.width
        let xRange = Int(floor(frame.minX * scale))..<Int(ceil(frame.maxX * scale))
        let yRange = Int(floor(frame.minY * scale))..<Int(ceil(frame.maxY * scale))
        var first = xRange.upperBound
        var last = xRange.lowerBound
        var brightest: CGFloat = 0
        for x in xRange {
            for y in yRange {
                guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB),
                      color.alphaComponent > 0.9 else { continue }
                brightest = max(brightest, color.redComponent)
                if color.redComponent > 0.42 {
                    first = min(first, x)
                    last = max(last, x)
                }
            }
        }
        precondition(brightest > 0.8, "Indicador demasiado oscuro")
        if clock {
            let left = CGFloat(first) / scale - frame.minX
            let right = frame.maxX - CGFloat(last + 1) / scale
            print("  Márgenes visibles de onda y reloj", left, right)
            precondition(abs(left - right) <= 1.5 && abs(right - 16) <= 1.5)
        }
    }

    @MainActor static func main() throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        checkPreferences()
        checkLayout()
        let model = OverlayModel()
        model.canCancelUpload = true
        model.presented = true
        model.elapsed = 12

        let state = AppState()
        state.phase = .recording
        state.levels = OverlaySnapshot.sampleLevels(at: 0.1)
        state.liveText = "Esta es una prueba de dictado en castellano."
        let window = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        window.backgroundColor = .clear
        window.isOpaque = false
        let host = NSHostingView(rootView: OverlayView(state: state, model: model, actions: OverlayActions()))
        host.sizingOptions = []
        window.contentView = host

        @discardableResult
        func render(_ id: String, _ appearance: OverlayAppearance, camera: CGSize = notch) throws -> CGRect {
            let layout = OverlayLayout(position: appearance.position, notch: camera)
            let size = layout.panelSize
            window.setContentSize(size)
            host.frame = NSRect(origin: .zero, size: size)
            model.layout = layout
            model.appearance = appearance
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.52))
            host.layoutSubtreeIfNeeded()
            let bounds = host.bounds
            guard let bitmap = host.bitmapImageRepForCachingDisplay(in: bounds) else { exit(1) }
            host.cacheDisplay(in: bounds, to: bitmap)
            let file = URL(fileURLWithPath: "build/Codex/isla-\(id).png")
            try bitmap.representation(using: .png, properties: [:])!.write(to: file)
            let content = model.islandFrame
            if id == "onda-tiempo" || id == "onda-tiempo-limite" {
                checkPixels(bitmap, in: content, clock: true)
            } else if state.phase == .transcribing || state.phase == .correcting {
                checkPixels(bitmap, in: content, clock: false)
            }
            let panel = layout.panelFrame(in: screen, visible: visible)
            let island = OverlayLayout.mouseRect(content, in: panel)
            print(id, content, "controles", model.controlsFrame)
            fflush(stdout)
            precondition(!content.isEmpty && bounds.insetBy(dx: -1, dy: -1).contains(content), "\(id) fuera del panel \(content) \(bounds)")
            if appearance.showsControls && (state.phase == .recording || state.phase == .transcribing) {
                let buttons = model.controlsFrame
                let clickable = OverlayLayout.mouseRect(buttons, in: panel)
                precondition(buttons.width == (state.phase == .recording ? 80 : 24), "\(id) \(buttons)")
                precondition(island.contains(clickable), "\(id) botones \(clickable) fuera de \(island)")
                if layout.integrated {
                    precondition(clickable.minX >= screen.midX + camera.width / 2)
                }
            } else {
                precondition(model.controlsFrame.isEmpty, id)
            }
            let margin = OverlayLayout.shadowMargin
            if layout.integrated {
                precondition(abs(island.maxY - screen.maxY) < 1)
                precondition(island.minX <= screen.midX - camera.width / 2 && island.maxX >= screen.midX + camera.width / 2)
            } else {
                precondition(visible.contains(island))
                switch layout.position.anchor.x {
                case 0: precondition(abs(island.minX - visible.minX - margin) < 1, id)
                case 1: precondition(abs(visible.maxX - island.maxX - margin) < 1, id)
                default: precondition(abs(island.midX - visible.midX) < 1, id)
                }
                if layout.position.anchor.y == 0 {
                    precondition(abs(visible.maxY - island.maxY - margin) < 1, id)
                } else {
                    precondition(abs(island.minY - visible.minY - margin) < 1, id)
                }
            }
            return content
        }

        let full = OverlayAppearance()
        let integrated = try render("grabando", full)
        precondition(integrated.width == 600 && integrated.height > notch.height)
        state.isPaused = true
        try render("pausa", full)
        state.isPaused = false
        let notchWave = try render("muesca-onda", full.using(.wave))
        precondition(notchWave.width < 400 && notchWave.height == notch.height)
        precondition(notchWave.midX < model.layout.panelSize.width / 2)
        try render("muesca-compacta", full.using(.compact))
        var floating = full
        for position in OverlayPosition.allCases where position != .notch {
            floating.position = position
            let compact = try render(position.rawValue, floating.using(.compact))
            precondition(compact.width < 300 && compact.height == 42)
        }
        let external = try render("externa", full.using(.wave), camera: .zero)
        precondition(external.width <= 130 && external.height == 42)
        let single = try render("solo-onda", floating.using(.wave))
        precondition(single.size == external.size)
        var timedWave = OverlayAppearance(position: .bottom, showsResult: false).using(.wave)
        timedWave.showsTimer = true
        let timed = try render("onda-tiempo", timedWave)
        let clockWidth = OverlayLayout.timerWidth(12)
        precondition(abs(timed.width - single.width - 9 - clockWidth + 1) <= 1 && timed.height == single.height)
        precondition(timed.width < 165 && timedWave.isVisible(in: .transcribing) && !timedWave.isVisible(in: .done(pasted: true)))
        model.elapsed = 598
        let nearLimit = try render("onda-tiempo-limite", timedWave)
        precondition(nearLimit == timed)
        model.elapsed = 12
        timedWave.showsPreview = true
        let expanded = try render("onda-tiempo-texto", timedWave)
        precondition(expanded.width == 580 && expanded.height > timed.height)
        precondition(abs(timed.midX - expanded.midX) < 1 && abs(timed.maxY - expanded.maxY) < 1)
        timedWave.showsPreview = false
        let collapsed = try render("onda-tiempo-replegada", timedWave)
        precondition(collapsed == timed)
        let card = try render("flotante", floating)
        precondition(card.width == 580 && card.height > single.height)
        var sparse = floating.using(.wave)
        sparse.showsWave = false
        sparse.showsPreview = true
        let textOnly = try render("solo-texto", sparse)
        precondition(textOnly.height < card.height)
        sparse.showsPreview = false
        sparse.showsControls = true
        try render("solo-controles", sparse)
        sparse.position = .notch
        let notchButtons = try render("muesca-botones", sparse)
        precondition(notchButtons.midX > model.layout.panelSize.width / 2)
        state.phase = .transcribing
        model.elapsed = nil
        let integratedProgress = try render("transcribiendo", full)
        precondition(integratedProgress.height == notch.height && integratedProgress.width < notch.width + 90)
        let upload = try render("enviando", floating.using(.compact))
        precondition(upload.size == CGSize(width: 42, height: 42))
        let progress = try render("procesando", timedWave)
        precondition(progress.size == upload.size && progress.midX == timed.midX && progress.maxY == timed.maxY)
        let fullProgress = try render("procesando-completo", floating)
        precondition(fullProgress == upload)
        state.phase = .correcting
        let correction = try render("corrigiendo", floating)
        precondition(correction == upload)
        state.phase = .failed("No se pudo conectar con ChatGPT. Comprueba tu conexión.")
        try render("aviso", full)
        state.phase = .done(pasted: true)
        state.liveText = String(repeating: "Una frase larga para comprobar el desplazamiento del texto. ", count: 10) + "Fin de la prueba."
        let result = try render("resultado", floating)
        precondition(result.height > card.height && abs(result.maxY - card.maxY) < 1)
        print("✓ Panel, estados, controles, zonas de clic y crecimiento desde abajo.")
    }
}
