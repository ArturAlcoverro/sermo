import AppKit
import Carbon.HIToolbox
import IOKit.hidsystem

/// Los modificadores aislados generan flagsChanged, no keyDown de Carbon.
struct RightOption {
    enum Input: Equatable { case press, release, chord, escape }
    private(set) var down = false

    mutating func flagsChanged(code: UInt16, flags: NSEvent.ModifierFlags) -> Input? {
        guard code == kVK_RightOption else {
            // Si el usuario está componiendo otro atajo, olvida también un primer toque.
            return .chord
        }
        let left = flags.rawValue & UInt(NX_DEVICELALTKEYMASK) != 0
        let right = flags.rawValue & UInt(NX_DEVICERALTKEYMASK) != 0
        // Algunos teclados no proporcionan bits laterales. El código de tecla ya
        // identifica el lado y permite usar el indicador genérico en ese caso.
        let pressed = right || (!left && flags.contains(.option))
        guard pressed != down else { return nil }
        down = pressed
        guard pressed else { return .release }
        let others: NSEvent.ModifierFlags = [.shift, .control, .command, .function]
        if left || !flags.intersection(others).isEmpty { return .chord }
        return .press
    }
}

@MainActor
final class RightOptionMonitor {
    private var monitors = [Any]()
    private var key = RightOption()
    private var tapDeadline: TimeInterval = 0
    var onInput: ((RightOption.Input, TimeInterval) -> Void)?
    var isEnabled: Bool { monitors.count == 2 }

    func setEnabled(_ enabled: Bool) {
        if enabled && isEnabled { return }
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        reset()
        guard enabled else { return }

        let events: NSEvent.EventTypeMask = [.flagsChanged, .keyDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: events, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
        }) { monitors.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: events, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
            return event
        }) { monitors.append(local) }
    }

    func reset() {
        key = RightOption()
        tapDeadline = 0
    }

    private func handle(_ event: NSEvent) {
        if event.type == .flagsChanged {
            guard event.keyCode == kVK_RightOption || key.down || event.timestamp <= tapDeadline else { return }
            if let input = key.flagsChanged(code: event.keyCode, flags: event.modifierFlags) {
                tapDeadline = input == .release ? event.timestamp + Trigger.doubleTapWindow : 0
                onInput?(input, event.timestamp)
            }
        } else if key.down || event.timestamp <= tapDeadline {
            tapDeadline = 0
            // Ignora el contenido de lo que se escribe. Solo distinguimos Esc del
            // resto para cancelar incluso si se mantiene pulsada Opción derecha.
            onInput?(key.down && event.keyCode == kVK_Escape ? .escape : .chord, event.timestamp)
        }
    }
}
