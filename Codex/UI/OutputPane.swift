import SwiftUI
import KeyboardShortcuts

struct OutputPane: View {
    @AppStorage(PrefKey.output) private var mode = OutputMode.paste.rawValue
    @AppStorage(PrefKey.restore) private var restore = true
    @Binding var appearance: OverlayAppearance
    @AppStorage(PrefKey.trimPeriod) private var trim = false
    @AppStorage(PrefKey.appendSpace) private var space = false
    @State private var shortcutUnavailable = false

    var body: some View {
        Form {
            Section {
                Picker(localized("When dictation ends"), selection: $mode) {
                    Text(localized("Paste into the active field")).tag(OutputMode.paste.rawValue)
                    Text(localized("Copy only")).tag(OutputMode.clipboard.rawValue)
                }
                Toggle(localized("Restore clipboard after pasting"), isOn: $restore)
                    .disabled(mode != OutputMode.paste.rawValue)
                Toggle(localized("Show text after pasting or copying"), isOn: $appearance.showsResult)
                    .disabled(!appearance.isEnabled)
                    .help(localized("The overlay shows the final text for 1.5 seconds. Sermo pastes it immediately."))
                if !appearance.isEnabled {
                    Text(localized("Turn on Show overlay in Appearance to see the final text.")).foregroundStyle(.secondary)
                }
            } header: { Text(localized("Output")) } footer: {
                Text(localized("If you switch apps or haven’t granted Accessibility access, press ⌘V to paste the text from the clipboard."))
            }
            Section {
                LabeledContent(localized("Paste Last Dictation")) {
                    ShortcutField(name: .pasteLast, onChange: checkShortcut)
                }
                if shortcutUnavailable {
                    HStack {
                        Text(localized("Shortcut unavailable. Check whether another app uses it.")).foregroundStyle(.orange)
                        Spacer()
                        Button(localized("Retry")) {
                            KeyboardShortcuts.enable(.pasteLast)
                            checkShortcut()
                        }
                    }
                }
            } header: { Text(localized("Keyboard shortcut")) } footer: {
                Text(localized("Place the cursor and press the shortcut. Even with history off, the last dictation stays in memory until you forget it or quit Sermo."))
            }
            .onAppear { checkShortcut() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                checkShortcut()
            }
            Section(localized("Formatting")) {
                Toggle(localized("Remove the final period"), isOn: $trim)
                Toggle(localized("Add a trailing space"), isOn: $space)
            }
        }
        .formStyle(.grouped)
    }

    private func checkShortcut() {
        shortcutUnavailable = KeyboardShortcuts.getShortcut(for: .pasteLast) != nil
            && !KeyboardShortcuts.isEnabled(for: .pasteLast)
    }
}
