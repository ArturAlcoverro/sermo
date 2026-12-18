import SwiftUI

struct AudioPane: View {
    @ObservedObject private var service = TranscriptionService.shared
    @Binding var appearance: OverlayAppearance
    @AppStorage(PrefKey.previewLanguage) private var previewLanguage = Preferences.defaultPreviewLanguage
    @AppStorage(PrefKey.deviceUID) private var device = ""
    @AppStorage(PrefKey.avoidBluetooth) private var avoidBluetooth = true
    @AppStorage(PrefKey.sound) private var sounds = true
    @AppStorage(PrefKey.volume) private var volume = 0.35
    @State private var devices = Microphone.available
    @ObservedObject private var languages = DraftLanguages.shared
    @Environment(\.locale) private var locale

    var body: some View {
        Form {
            Section {
                Picker(localized("Microphone"), selection: $device) {
                    Text(localized("Automatic")).tag("")
                    ForEach(devices) { Text($0.name).tag($0.id) }
                    if !device.isEmpty && !devices.contains(where: { $0.id == device }) {
                        Text(localized("Disconnected")).tag(device)
                    }
                }
                Toggle(localized("Avoid Bluetooth microphones in automatic mode"), isOn: $avoidBluetooth)
                    .disabled(!device.isEmpty)
                HStack {
                    Label(Microphone.select(uid: device, avoidBluetooth: avoidBluetooth, devices: devices)?.name
                          ?? localized("No microphone available"), systemImage: "mic")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(localized("Refresh")) { devices = Microphone.available }
                }
            } header: { Text(localized("Audio input")) } footer: {
                Text(localized("Sermo releases the microphone when you finish and discards audio while paused. Recording stops after 10 minutes of audio."))
            }
            Section {
                Toggle(localized("Live text"), isOn: $appearance.showsPreview)
                    .disabled(!appearance.isEnabled)
                if !appearance.isEnabled {
                    Text(localized("Turn on Show overlay in Appearance to see the live draft.")).foregroundStyle(.secondary)
                } else if appearance.showsPreview {
                    draftLanguagePicker
                }
            } header: { Text(localized("On-device preview")) } footer: {
                Text(localized("Apple generates the draft on this Mac using installed languages. \(service.choice.name) produces the final text. Choose the engine and dictation language in General."))
            }
            Section(localized("Sounds")) {
                Toggle(localized("Play sounds when dictation starts and ends"), isOn: $sounds)
                if sounds {
                    Slider(value: $volume, in: 0...1) { Text(localized("Volume")) }
                        .onChange(of: volume) { _, value in
                            if let sound = NSSound(named: "Tink"), !sound.isPlaying {
                                sound.volume = Float(value)
                                sound.play()
                            }
                        }
                }
            }
        }
        .formStyle(.grouped)
        .task { await languages.refresh() }
    }

    @ViewBuilder private var draftLanguagePicker: some View {
        Picker(localized("Draft language"), selection: $previewLanguage) {
            ForEach(sorted(languages.installed), id: \.self) { Text(name($0)).tag($0) }
            if !languages.available.isEmpty {
                Section(localized("Available to download")) {
                    ForEach(sorted(languages.available), id: \.self) { Text(name($0)).tag($0) }
                }
            }
            if !languages.installed.contains(previewLanguage), !languages.available.contains(previewLanguage) {
                Text(name(previewLanguage)).tag(previewLanguage)
            }
        }
        .disabled(!languages.loaded || languages.downloading != nil)

        if languages.available.contains(previewLanguage) {
            HStack {
                if languages.downloading != nil {
                    ProgressView().controlSize(.small)
                    Text(localized("Downloading speech model…"))
                } else {
                    if languages.failure == previewLanguage {
                        Text(localized("Couldn’t download the speech model. Try again.")).foregroundStyle(.orange)
                    } else {
                        Text(localized("Download Apple’s speech model to see live text.")).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(localized("Download")) { languages.download(previewLanguage) }
                }
            }
        } else if languages.loaded && !languages.installed.contains(previewLanguage) {
            Text(localized("This language isn’t installed. You’ll see the waveform until the final text is ready."))
                .foregroundStyle(.orange)
        }
    }

    private func sorted(_ codes: Set<String>) -> [String] {
        codes.sorted { name($0) < name($1) }
    }

    private func name(_ code: String) -> String {
        let name = locale.localizedString(forIdentifier: code) ?? code
        return name.prefix(1).uppercased(with: locale) + name.dropFirst()
    }
}
