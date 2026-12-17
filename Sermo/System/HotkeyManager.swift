import AppKit
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    #if SERMO_CODEX
    static let dictate = Self("dictate", initial: .init(.space, modifiers: [.option, .shift]))
    static let pasteLast = Self("pasteLast", initial: .init(.v, modifiers: [.option, .command]))
    #else
    static let dictate = Self("dictate", initial: .init(.space, modifiers: [.option]))
    #endif
    static let cancelDictation = Self("cancelDictation", initial: .init(.escape))
}

/// Escucha el atajo global de dictado (configurable) y, opcionalmente, la tecla Fn (🌐).
/// Emite eventos de pulsar/soltar; la lógica de "mantener vs. pulsar" vive en DictationController.
@MainActor
final class HotkeyManager {
    var onPress: (() -> Void)?
    var onRelease: (() -> Void)?
    #if SERMO_CODEX
    var onPasteLast: (() -> Void)?
    #endif
    var onCancel: (() -> Void)?
    /// Se pulsó otra tecla mientras Fn estaba pulsada (p. ej. Fn+flecha): no era un dictado.
    var onFnChord: (() -> Void)?

    private var fnMonitors: [Any] = []
    private var fnIsDown = false

    init() {
        #if SERMO_CODEX
        Self.migratePasteLast()
        // Al soltar V solo se pega una vez, aunque el teclado repita la pulsación.
        KeyboardShortcuts.onKeyUp(for: .pasteLast) { [weak self] in self?.onPasteLast?() }
        #endif
        KeyboardShortcuts.onKeyDown(for: .dictate) { [weak self] in self?.onPress?() }
        KeyboardShortcuts.onKeyUp(for: .dictate) { [weak self] in self?.onRelease?() }
        KeyboardShortcuts.onKeyDown(for: .cancelDictation) { [weak self] in self?.onCancel?() }
        // Esc solo se captura mientras se está dictando, para no robárselo a otras apps.
        KeyboardShortcuts.disable(.cancelDictation)
    }

    #if SERMO_CODEX
    private static func migratePasteLast() {
        // La biblioteca guarda el valor inicial como preferencia en el primer arranque.
        let defaults = UserDefaults.standard
        let key = "didMigratePasteLastV2"
        guard !defaults.bool(forKey: key) else { return }
        if KeyboardShortcuts.Name.pasteLast.shortcut == .init(.v, modifiers: [.control, .option]) {
            KeyboardShortcuts.reset(.pasteLast)
        }
        defaults.set(true, forKey: key)
    }
    #endif

    func setCancelEnabled(_ enabled: Bool) {
        if enabled {
            KeyboardShortcuts.enable(.cancelDictation)
        } else {
            KeyboardShortcuts.disable(.cancelDictation)
        }
    }

    /// La tecla Fn no se puede registrar como atajo normal: se detecta con monitores de eventos,
    /// que requieren permiso de Accesibilidad.
    func setFnKeyEnabled(_ enabled: Bool) {
        fnMonitors.forEach(NSEvent.removeMonitor)
        fnMonitors.removeAll()
        fnIsDown = false
        guard enabled else { return }

        let flagsHandler: (NSEvent) -> Void = { [weak self] event in
            guard event.keyCode == 63 else { return } // kVK_Function
            let down = event.modifierFlags.contains(.function)
            Task { @MainActor in self?.handleFn(down: down) }
        }
        let keyHandler: (NSEvent) -> Void = { [weak self] _ in
            Task { @MainActor in
                guard let self, self.fnIsDown else { return }
                self.onFnChord?()
            }
        }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: flagsHandler) {
            fnMonitors.append(m)
        }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: .keyDown, handler: keyHandler) {
            fnMonitors.append(m)
        }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged, handler: { flagsHandler($0); return $0 }) {
            fnMonitors.append(m)
        }
    }

    private func handleFn(down: Bool) {
        guard down != fnIsDown else { return }
        fnIsDown = down
        if down { onPress?() } else { onRelease?() }
    }
}
