import AVFoundation
import KeyboardShortcuts
import SwiftUI

@MainActor
func validateShortcut(_ shortcut: KeyboardShortcuts.Shortcut, for name: KeyboardShortcuts.Name) -> KeyboardShortcuts.ValidationResult {
    // TextInserter envía ⌘V. Volver a capturarlo aquí provocaría un bucle.
    if shortcut == .init(.v, modifiers: .command) {
        return .disallow(reason: localized("Sermo uses ⌘V to paste text. Choose another shortcut."))
    }
    let other: KeyboardShortcuts.Name = name == .pasteLast ? .dictate : .pasteLast
    if shortcut == other.shortcut {
        return .disallow(reason: localized("Choose different shortcuts for dictation and pasting the last dictation."))
    }
    return .allow
}

/// El control nativo de KeyboardShortcuts toma sus dos indicaciones del idioma
/// de macOS. El registro, la validación y la persistencia siguen en la biblioteca.
struct ShortcutField: NSViewRepresentable {
    let name: KeyboardShortcuts.Name
    var onChange: () -> Void

    final class Coordinator {
        var observation: NSKeyValueObservation?
        var onChange: (() -> Void)?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> KeyboardShortcuts.RecorderCocoa {
        let coordinator = context.coordinator
        let recorder = KeyboardShortcuts.RecorderCocoa(for: name) { _ in
            DictationController.shared.refreshShortcutLabels()
            coordinator.onChange?()
        }
        recorder.validateShortcut = { validateShortcut($0, for: name) }

        let idle = recorder.placeholderString
        let record = localized("Record Shortcut")
        let press = localized("Press Shortcut")
        coordinator.observation = recorder.observe(\.placeholderString, options: [.initial, .new]) { field, _ in
            Task { @MainActor [weak field] in
                guard let field, let text = field.placeholderString, text != record, text != press else { return }
                field.placeholderString = text == idle ? record : press
            }
        }
        return recorder
    }

    func updateNSView(_ recorder: KeyboardShortcuts.RecorderCocoa, context: Context) {
        context.coordinator.onChange = onChange
        recorder.shortcutName = name
    }
}

private enum Pane: String, CaseIterable, Identifiable {
    case general, appearance, audio, output, dictionary, history
    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .appearance: localized("Appearance")
        case .audio: localized("Voice & Language")
        case .output: localized("Text & Pasting")
        case .dictionary: localized("Dictionary")
        case .history: localized("History")
        }
    }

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
    @AppStorage(AppLanguage.preference) private var appLanguage = AppLanguage.english
    @ObservedObject private var controller = DictationController.shared
    @State private var busy = false
    @State private var login = LoginItemSettings()
    @State private var mic: AVAuthorizationStatus = .notDetermined
    @State private var trusted = false
    @AppStorage(DockIcon.preference) private var icon = DockIcon.defaultIcon.rawValue

    var body: some View {
        NavigationSplitView {
            List(Pane.allCases, selection: $pane) { item in
                Label(item.title, systemImage: item.symbol).tag(item)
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
                case .general: GeneralPane(busy: busy, login: login, mic: $mic, trusted: trusted, appLanguage: $appLanguage)
                case .appearance: AppearancePane(appearance: $controller.appearance)
                case .audio: AudioPane(appearance: $controller.appearance)
                case .output: OutputPane(appearance: $controller.appearance)
                case .dictionary: DictionarySettingsView()
                case .history: HistoryPane()
                }
            }
            .navigationTitle((pane ?? .general).title)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .environment(\.locale, appLanguage.locale)
        .id(appLanguage)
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
    @Binding var appLanguage: AppLanguage
    @AppStorage(PrefKey.mode) private var mode = TriggerMode.automatic.rawValue
    @AppStorage(PrefKey.rightOption) private var rightOption = false
    @AppStorage(PrefKey.useFn) private var useFn = false
    @State private var shortcutAvailable = true

    private var hint: String {
        switch TriggerMode(rawValue: mode) ?? .automatic {
        case .holdAndDoubleTap: localized("Hold to dictate and release to finish. Double-tap for hands-free dictation, then tap once to finish. Press Esc to cancel.")
        case .automatic: localized("Hold to dictate and release to finish, or tap once to start and again to finish.")
        case .hold: localized("Hold the shortcut while speaking. Release to finish.")
        case .toggle: localized("Tap once to start and again to finish.")
        case .doubleTap: localized("Double-tap to start and tap once to finish.")
        }
    }

    var body: some View {
        Form {
            Section {
                Picker(selection: $appLanguage) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(verbatim: language.name).tag(language)
                    }
                } label: {
                    Label(localized("App language"), systemImage: "globe")
                }
            }

            TranscriptionSections(busy: busy)

            Section(localized("Permissions")) {
                status("mic.fill", title: localized("Microphone"), info: localized("Records your voice when you start dictating."),
                       ready: mic == .authorized, button: mic == .notDetermined ? localized("Allow…") : localized("Open Settings")) {
                    if mic == .notDetermined {
                        Task { _ = await Permissions.requestMicrophone(); mic = Permissions.microphoneStatus }
                    } else { Permissions.openMicrophoneSettings() }
                }
                status("accessibility", title: localized("Accessibility"),
                       info: localized("Detects Right Option and lets Sermo paste automatically."),
                       ready: trusted, button: localized("Allow Access…")) {
                    Permissions.promptAccessibility()
                    Permissions.openAccessibilitySettings()
                }
            }

            Section {
                Picker(localized("Dictation shortcut"), selection: $rightOption) {
                    Text(localized("Right Option (⌥)")).tag(true)
                    Text(localized("Key combination")).tag(false)
                }
                .onChange(of: rightOption) {
                    DictationController.shared.applyShortcuts(trusted: trusted)
                    checkShortcut()
                }
                if !rightOption {
                    LabeledContent(localized("Shortcut")) {
                        ShortcutField(name: .dictate, onChange: checkShortcut)
                    }
                }
                if !shortcutAvailable {
                    Text(rightOption ? localized("Allow Accessibility access to use Right Option.") : localized("Choose a shortcut or start dictating from the menu bar."))
                        .foregroundStyle(.orange)
                }
                Picker(localized("Activation"), selection: $mode) {
                    Text(localized("Hold or double-tap")).tag(TriggerMode.holdAndDoubleTap.rawValue)
                    Text(localized("Tap or hold")).tag(TriggerMode.automatic.rawValue)
                    Text(localized("Hold")).tag(TriggerMode.hold.rawValue)
                    Text(localized("Single tap")).tag(TriggerMode.toggle.rawValue)
                    Text(localized("Double-tap")).tag(TriggerMode.doubleTap.rawValue)
                }
                Toggle(localized("Also use Fn / 🌐"), isOn: $useFn)
                    .disabled(!trusted)
                    .onChange(of: useFn) { DictationController.shared.applyShortcuts(trusted: trusted) }
                if useFn {
                    Text(localized("In System Settings › Keyboard, set the 🌐 key to Do Nothing."))
                        .font(.caption).foregroundStyle(.secondary)
                }
            } header: { Text(localized("Keyboard shortcut")) } footer: { Text(hint) }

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
                    .accessibilityLabel(localized("Available"))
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
            Toggle(localized("Open Sermo at login"), isOn: Binding(
                get: { login.enabled ?? false }, set: login.setEnabled
            ))
            .disabled(login.enabled == nil || login.saving)
            .redacted(reason: login.enabled == nil ? .placeholder : [])
            if let error = login.error { Text(error).foregroundStyle(.orange) }
        }
    }
}
