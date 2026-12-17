import SwiftUI
import KeyboardShortcuts

struct OutputPane: View {
    @AppStorage(PrefKey.output) private var mode = OutputMode.paste.rawValue
    @AppStorage(PrefKey.restore) private var restore = true
    @Binding var appearance: OverlayAppearance
    @AppStorage(PrefKey.trimPeriod) private var trim = false
    @AppStorage(PrefKey.appendSpace) private var space = false
    @State private var sample = ""
    @State private var shortcutUnavailable = false

    var body: some View {
        Form {
            Section {
                Picker("Al terminar", selection: $mode) {
                    Text("Pegar en el campo activo").tag(OutputMode.paste.rawValue)
                    Text("Solo copiar").tag(OutputMode.clipboard.rawValue)
                }
                Toggle("Restaurar el portapapeles después de pegar", isOn: $restore)
                    .disabled(mode != OutputMode.paste.rawValue)
                Toggle("Mostrar el texto después de pegarlo o copiarlo", isOn: $appearance.showsResult)
                    .disabled(!appearance.isEnabled)
                    .help("El texto final aparece en el panel durante 1,5 segundos. El pegado es inmediato.")
                if !appearance.isEnabled {
                    Text("Para ver el resultado, activa «Mostrar panel» en Apariencia.").foregroundStyle(.secondary)
                }
            } header: { Text("Resultado") } footer: {
                Text("Si cambias de aplicación o falta el permiso de Accesibilidad, el texto queda en el portapapeles para pegarlo con ⌘V.")
            }
            Section {
                KeyboardShortcuts.Recorder("Pegar el último dictado", name: .pasteLast) { _ in
                    DictationController.shared.refreshShortcutLabels()
                    checkShortcut()
                }
                .shortcutValidation { validateShortcut($0, for: .pasteLast) }
                if shortcutUnavailable {
                    HStack {
                        Text("Atajo no disponible. Comprueba si lo usa otra aplicación.").foregroundStyle(.orange)
                        Spacer()
                        Button("Reintentar") {
                            KeyboardShortcuts.enable(.pasteLast)
                            checkShortcut()
                        }
                    }
                }
            } header: { Text("Atajo de teclado") } footer: {
                Text("Pon el cursor donde quieras y pulsa el atajo. El último dictado queda en memoria hasta que lo olvides o salgas de Sermo, incluso con el historial desactivado.")
            }
            .onAppear { checkShortcut() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                checkShortcut()
            }
            Section("Formato") {
                Toggle("Quitar el punto final", isOn: $trim)
                Toggle("Añadir un espacio al final", isOn: $space)
            }
            Section {
                TextEditor(text: $sample).frame(minHeight: 100).font(.body)
                    .overlay(alignment: .topLeading) {
                        if sample.isEmpty {
                            Text("Haz clic aquí y usa el atajo de dictado…")
                                .padding(.leading, 5).foregroundStyle(.tertiary).allowsHitTesting(false)
                        }
                    }
                HStack {
                    Spacer()
                    Button("Vaciar") { sample = "" }.disabled(sample.isEmpty)
                }
            } header: { Text("Probar el pegado") }
        }
        .formStyle(.grouped)
    }

    private func checkShortcut() {
        shortcutUnavailable = KeyboardShortcuts.getShortcut(for: .pasteLast) != nil
            && !KeyboardShortcuts.isEnabled(for: .pasteLast)
    }
}
