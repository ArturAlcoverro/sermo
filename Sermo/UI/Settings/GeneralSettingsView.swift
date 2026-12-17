import AVFoundation
import KeyboardShortcuts
import ServiceManagement
import SwiftUI

struct GeneralSettingsView: View {
    @AppStorage(PrefKey.useFnKey) private var useFnKey = false
    @AppStorage(PrefKey.outputMode) private var outputMode = OutputMode.paste.rawValue
    @AppStorage(PrefKey.restoreClipboard) private var restoreClipboard = true
    @AppStorage(PrefKey.playSounds) private var playSounds = true

    @State private var micStatus = Permissions.microphoneStatus
    @State private var accessibilityTrusted = Permissions.isAccessibilityTrusted
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                KeyboardShortcuts.Recorder("Atajo de dictado:", name: .dictate)
                Toggle("Usar también la tecla Fn (🌐)", isOn: $useFnKey)
                    .onChange(of: useFnKey) { DictationController.shared.applyPreferences() }
                if useFnKey {
                    Text("Para que Fn no abra emojis ni el dictado de Apple, ve a Ajustes del Sistema › Teclado y en \"Pulsar tecla 🌐 para\" elige \"No hacer nada\".")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } header: {
                Text("Atajo")
            } footer: {
                Text("Mantén pulsado para dictar y suelta para transcribir. Una pulsación corta activa el modo manos libres: vuelve a pulsar para terminar. Esc cancela.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Resultado") {
                Picker("Al terminar", selection: $outputMode) {
                    ForEach(OutputMode.allCases) { Text($0.title).tag($0.rawValue) }
                }
                Toggle("Restaurar el contenido anterior del portapapeles tras pegar", isOn: $restoreClipboard)
                    .disabled(outputMode != OutputMode.paste.rawValue)
                Toggle("Sonidos al empezar y terminar", isOn: $playSounds)
                Toggle("Abrir al iniciar sesión", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { setLaunchAtLogin(launchAtLogin) }
            }

            Section("Permisos") {
                PermissionRow(
                    title: "Micrófono",
                    detail: "Para grabar tu voz.",
                    granted: micStatus == .authorized,
                    action: {
                        if micStatus == .notDetermined {
                            Task { _ = await Permissions.requestMicrophone(); micStatus = Permissions.microphoneStatus }
                        } else {
                            Permissions.openMicrophoneSettings()
                        }
                    }
                )
                PermissionRow(
                    title: "Accesibilidad",
                    detail: "Para pegar el texto en la app activa y detectar la tecla Fn.",
                    granted: accessibilityTrusted,
                    action: {
                        Permissions.promptAccessibility()
                        Permissions.openAccessibilitySettings()
                    }
                )
            }
        }
        .formStyle(.grouped)
        .onReceive(timer) { _ in
            micStatus = Permissions.microphoneStatus
            let trusted = Permissions.isAccessibilityTrusted
            if trusted != accessibilityTrusted {
                accessibilityTrusted = trusted
                DictationController.shared.applyPreferences()
            }
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Sermo: no se pudo cambiar el inicio automático: %@", error.localizedDescription)
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}

private struct PermissionRow: View {
    let title: String
    let detail: String
    let granted: Bool
    let action: () -> Void

    var body: some View {
        HStack {
            Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(granted ? .green : .orange)
            VStack(alignment: .leading) {
                Text(title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !granted {
                Button("Conceder…", action: action)
            }
        }
    }
}
