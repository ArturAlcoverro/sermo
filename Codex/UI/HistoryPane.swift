import SwiftUI

struct HistoryPane: View {
    @AppStorage(PrefKey.historyDays) private var days = 0
    @ObservedObject private var history = History.shared
    @ObservedObject private var controller = DictationController.shared
    @State private var query = ""
    @State private var confirmClear = false
    @State private var copied: UUID?

    private var filtered: [Transcript] {
        history.items.filter { query.isEmpty || $0.text.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        Form {
            Section {
                Picker("Guardar el texto en este Mac", selection: $days) {
                    Text("No guardar").tag(0)
                    Text("24 horas").tag(1)
                    Text("7 días").tag(7)
                    Text("30 días").tag(30)
                }
                .onChange(of: days) { history.prune() }
                if controller.lastText != nil {
                    Button("Olvidar el último dictado en memoria") { controller.forgetLast() }
                }
                if controller.canRetry {
                    Button("Descartar el audio pendiente") { controller.discardRetry() }
                }
                if history.failure {
                    Text("No se pudo actualizar el historial del Mac.").foregroundStyle(.orange)
                }
            } header: { Text("Privacidad") } footer: {
                Text("Se guardan hasta 200 textos. Al reducir el plazo se eliminan los anteriores. El último dictado sigue en memoria para volver a pegarlo hasta que lo olvides o salgas. Si falla la transcripción, se conserva el audio en memoria durante cinco minutos o hasta el próximo dictado.")
            }
            if days > 0 {
                Section {
                    if history.items.isEmpty {
                        ContentUnavailableView("Todavía no hay dictados", systemImage: "waveform")
                    } else {
                        HStack {
                            TextField("Buscar en los dictados", text: $query).textFieldStyle(.roundedBorder)
                            Button("Borrar todo…", role: .destructive) { confirmClear = true }
                        }
                        if filtered.isEmpty { Text("Sin coincidencias").foregroundStyle(.secondary) }
                        ForEach(filtered) { item in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(item.text).textSelection(.enabled)
                                HStack {
                                    Text(item.date, format: .dateTime.day().month().hour().minute())
                                    Text("· \(item.seconds, specifier: "%.1f") s")
                                    Spacer()
                                    Button(copied == item.id ? "Copiado" : "Copiar") {
                                        NSPasteboard.general.clearContents()
                                        NSPasteboard.general.setString(item.text, forType: .string)
                                        copied = item.id
                                    }
                                    Button("Eliminar", role: .destructive) { history.remove(item) }
                                }
                                .buttonStyle(.borderless).font(.caption).foregroundStyle(.secondary)
                            }.padding(.vertical, 4)
                        }
                    }
                } header: { Text("Dictados recientes") }
            }
        }
        .formStyle(.grouped)
        .onAppear { history.prune() }
        .confirmationDialog("¿Borrar todo el historial de este Mac?", isPresented: $confirmClear) {
            Button("Borrar historial", role: .destructive) { history.clear(); controller.forgetLast() }
            Button("Cancelar", role: .cancel) {}
        }
    }
}
