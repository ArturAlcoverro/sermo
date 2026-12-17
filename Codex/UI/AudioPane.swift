import SwiftUI
import Speech

struct AudioPane: View {
    @ObservedObject private var service = TranscriptionService.shared
    @Binding var appearance: OverlayAppearance
    @AppStorage(PrefKey.previewLanguage) private var previewLanguage = "es_ES"
    @AppStorage(PrefKey.deviceUID) private var device = ""
    @AppStorage(PrefKey.avoidBluetooth) private var avoidBluetooth = true
    @AppStorage(PrefKey.sound) private var sounds = true
    @AppStorage(PrefKey.volume) private var volume = 0.35
    @State private var devices = Microphone.available
    @State private var locales = [String]()
    @State private var loaded = false
    private let spanish = Locale(identifier: "es_ES")

    var body: some View {
        Form {
            Section {
                Picker("Micrófono", selection: $device) {
                    Text("Automático").tag("")
                    ForEach(devices) { Text($0.name).tag($0.id) }
                    if !device.isEmpty && !devices.contains(where: { $0.id == device }) {
                        Text("Desconectado").tag(device)
                    }
                }
                Toggle("Evitar el micrófono Bluetooth en modo automático", isOn: $avoidBluetooth)
                    .disabled(!device.isEmpty)
                HStack {
                    Label(Microphone.select(uid: device, avoidBluetooth: avoidBluetooth, devices: devices)?.name
                          ?? "Sin micrófono disponible", systemImage: "mic")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Actualizar") { devices = Microphone.available }
                }
            } header: { Text("Entrada de audio") } footer: {
                Text("El micrófono se libera al terminar. En pausa se descarta el sonido. El dictado termina al llegar a 10 minutos de audio.")
            }
            Section {
                Toggle("Texto en directo", isOn: $appearance.showsPreview)
                    .disabled(!appearance.isEnabled)
                if !appearance.isEnabled {
                    Text("Para ver el borrador, activa «Mostrar panel» en Apariencia.").foregroundStyle(.secondary)
                } else if appearance.showsPreview {
                    Picker("Idioma del borrador", selection: $previewLanguage) {
                        ForEach(locales, id: \.self) { Text(name($0)).tag($0) }
                        if !locales.contains(previewLanguage) { Text(name(previewLanguage)).tag(previewLanguage) }
                    }
                    if loaded && !locales.contains(previewLanguage) {
                        Text("Este idioma no está instalado. Verás la onda hasta que llegue el texto final.")
                            .foregroundStyle(.orange)
                    }
                }
            } header: { Text("Vista previa local") } footer: {
                Text("Apple genera el borrador en este Mac con los idiomas instalados. El texto que se pega lo genera \(service.choice.name). Elige el motor y su idioma en General.")
            }
            Section("Avisos") {
                Toggle("Sonidos al empezar y terminar", isOn: $sounds)
                if sounds {
                    Slider(value: $volume, in: 0...1) { Text("Volumen") }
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
        .task {
            locales = await SpeechTranscriber.installedLocales.map(\.identifier).sorted { name($0) < name($1) }
            loaded = true
        }
    }

    private func name(_ code: String) -> String {
        (spanish.localizedString(forIdentifier: code) ?? code).capitalized(with: spanish)
    }
}
