import AVFoundation
import KeyboardShortcuts
import SwiftUI

@MainActor
func validateShortcut(_ shortcut: KeyboardShortcuts.Shortcut, for name: KeyboardShortcuts.Name) -> KeyboardShortcuts.ValidationResult {
    // TextInserter envía ⌘V. Volver a capturarlo aquí provocaría un bucle.
    if shortcut == .init(.v, modifiers: .command) {
        return .disallow(reason: "Sermo usa ⌘V para escribir el texto. Elige otra combinación.")
    }
    let other: KeyboardShortcuts.Name = name == .pasteLast ? .dictate : .pasteLast
    if shortcut == other.shortcut {
        return .disallow(reason: "Elige atajos distintos para dictar y para pegar el último dictado.")
    }
    return .allow
}

private enum Pane: String, CaseIterable, Identifiable {
    case general = "General", appearance = "Apariencia", audio = "Voz e idioma"
    case output = "Texto y pegado", dictionary = "Diccionario", history = "Historial"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .general: "slider.horizontal.3"
        case .appearance: "paintpalette"
        case .audio: "waveform"
        case .output: "text.cursor"
        case .dictionary: "character.book.closed"
        case .history: "clock.arrow.circlepath"
        }
    }
}

struct SettingsView: View {
    @State private var pane: Pane? = .general
    @ObservedObject private var controller = DictationController.shared
    @State private var busy = false
    @State private var login = LoginItemSettings()
    @State private var mic: AVAuthorizationStatus = .notDetermined
    @State private var trusted = false
    @AppStorage(DockIcon.preference) private var icon = DockIcon.defaultIcon.rawValue

    var body: some View {
        NavigationSplitView {
            List(Pane.allCases, selection: $pane) { item in
                Label(item.rawValue, systemImage: item.symbol).tag(item)
            }
            .navigationSplitViewColumnWidth(min: 177, ideal: 192, max: 228)
            .safeAreaInset(edge: .bottom, alignment: .leading) {
                HStack(spacing: 8) {
                    Image(nsImage: (DockIcon(rawValue: icon) ?? .defaultIcon).image)
                        .resizable().interpolation(.high).frame(width: 44, height: 44)
                        .accessibilityHidden(true)
                    Text("Sermo").font(.title2.weight(.semibold)).foregroundStyle(.secondary)
                }.padding(14)
            }
        } detail: {
            Group {
                switch pane ?? .general {
                case .general: GeneralPane(busy: busy, login: login, mic: $mic, trusted: trusted)
                case .appearance: AppearancePane(appearance: $controller.appearance)
                case .audio: AudioPane(appearance: $controller.appearance)
                case .output: OutputPane(appearance: $controller.appearance)
                case .dictionary: DictionarySettingsView()
                case .history: HistoryPane()
                }
            }
            .navigationTitle(pane?.rawValue ?? "General")
            .toolbar {
                Button(controller.isDemonstrating ? "Detener prueba" : "Probar en pantalla",
                       systemImage: controller.isDemonstrating ? "stop.circle" : "play.rectangle") {
                    controller.showDemo()
                }
                    .labelStyle(.titleAndIcon)
                    .disabled(!controller.isDemonstrating && (busy || !controller.appearance.isVisible(in: .recording)))
                    .help("Prueba el panel durante 12 segundos sin usar el micrófono")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 775, minHeight: 545)
        .onAppear { refreshSystemSettings() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshSystemSettings()
        }
        .onReceive(AppState.shared.$phase.map(\.isBusy).removeDuplicates()) { busy = $0 }
    }

    // Los permisos pueden cambiar al volver de Ajustes del Sistema. Cambiar
    // de pestaña o desplazar la lista no debe consultar servicios del sistema.
    private func refreshSystemSettings() {
        login.refresh()
        mic = Permissions.microphoneStatus
        trusted = Permissions.isAccessibilityTrusted
        if trusted != controller.shortcutAccess { controller.applyShortcuts(trusted: trusted) }
    }
}

private struct GeneralPane: View {
    let busy: Bool
    let login: LoginItemSettings
    @Binding var mic: AVAuthorizationStatus
    let trusted: Bool
    @AppStorage(PrefKey.mode) private var mode = TriggerMode.automatic.rawValue
    @AppStorage(PrefKey.rightOption) private var rightOption = false
    @AppStorage(PrefKey.useFn) private var useFn = false
    @State private var shortcutAvailable = true

    private var hint: String {
        switch TriggerMode(rawValue: mode) ?? .automatic {
        case .holdAndDoubleTap: "Mantén pulsado para dictar y suelta para terminar. Dos toques activan el modo manos libres. Otro toque termina el dictado. Esc cancela."
        case .automatic: "Mantén el atajo y suelta para terminar. Si das un toque, seguirás grabando hasta que vuelvas a pulsar."
        case .hold: "Habla mientras mantienes pulsado el atajo. Suéltalo para terminar."
        case .toggle: "Pulsa una vez para empezar y otra para terminar."
        case .doubleTap: "Pulsa dos veces seguidas para empezar y una vez para terminar."
        }
    }

    var body: some View {
        Form {
            TranscriptionSections(busy: busy)

            Section("Permisos") {
                status("mic.fill", title: "Micrófono", info: "Para grabar tu voz al activar el dictado.",
                       ready: mic == .authorized, button: mic == .notDetermined ? "Permitir…" : "Abrir ajustes") {
                    if mic == .notDetermined {
                        Task { _ = await Permissions.requestMicrophone(); mic = Permissions.microphoneStatus }
                    } else { Permissions.openMicrophoneSettings() }
                }
                status("accessibility", title: "Accesibilidad",
                       info: "Para detectar Opción derecha y pegar automáticamente.",
                       ready: trusted, button: "Autorizar…") {
                    Permissions.promptAccessibility()
                    Permissions.openAccessibilitySettings()
                }
            }

            Section {
                Picker("Dictar", selection: $rightOption) {
                    Text("Opción derecha (⌥)").tag(true)
                    Text("Combinación de teclas").tag(false)
                }
                .onChange(of: rightOption) {
                    DictationController.shared.applyShortcuts(trusted: trusted)
                    checkShortcut()
                }
                if !rightOption {
                    KeyboardShortcuts.Recorder("Combinación", name: .dictate) { _ in
                        DictationController.shared.refreshShortcutLabels()
                        checkShortcut()
                    }
                        .shortcutValidation { validateShortcut($0, for: .dictate) }
                }
                if !shortcutAvailable {
                    Text(rightOption ? "Activa Accesibilidad para detectar Opción derecha." : "Elige un atajo o usa el menú de la barra superior.")
                        .foregroundStyle(.orange)
                }
                Picker("Activación", selection: $mode) {
                    Text("Mantener o doble toque").tag(TriggerMode.holdAndDoubleTap.rawValue)
                    Text("Toque o mantener pulsado").tag(TriggerMode.automatic.rawValue)
                    Text("Mantener pulsado").tag(TriggerMode.hold.rawValue)
                    Text("Un toque").tag(TriggerMode.toggle.rawValue)
                    Text("Doble toque").tag(TriggerMode.doubleTap.rawValue)
                }
                Toggle("Usar también Fn / 🌐", isOn: $useFn)
                    .disabled(!trusted)
                    .onChange(of: useFn) { DictationController.shared.applyShortcuts(trusted: trusted) }
                if useFn {
                    Text("En Ajustes del Sistema › Teclado, elige «No hacer nada» para la tecla 🌐.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } header: { Text("Atajo de teclado") } footer: { Text(hint) }

            LoginItemSection(login: login)
        }
        .formStyle(.grouped)
        .onAppear { checkShortcut() }
        .onChange(of: trusted) { checkShortcut() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            checkShortcut()
        }
    }

    private func checkShortcut() {
        shortcutAvailable = rightOption ? DictationController.shared.rightOptionEnabled : KeyboardShortcuts.isEnabled(for: .dictate)
    }

    private func status(_ symbol: String, title: String, info: String, ready: Bool,
                        button: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).frame(width: 22).font(.title3).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).fontWeight(.medium)
                Text(info).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if ready {
                Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(.green)
                    .accessibilityLabel("Disponible")
            } else {
                Button(button, action: action).buttonStyle(.bordered)
            }
        }.padding(.vertical, 3)
    }
}

private struct LoginItemSection: View {
    @ObservedObject var login: LoginItemSettings

    var body: some View {
        Section {
            Toggle("Abrir Sermo al iniciar sesión", isOn: Binding(
                get: { login.enabled ?? false }, set: login.setEnabled
            ))
            .disabled(login.enabled == nil || login.saving)
            .redacted(reason: login.enabled == nil ? .placeholder : [])
            if let error = login.error { Text(error).foregroundStyle(.orange) }
        }
    }
}
