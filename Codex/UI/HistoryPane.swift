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
                Picker(localized("Keep transcripts on this Mac"), selection: $days) {
                    Text(localized("Don’t save")).tag(0)
                    Text(localized("24 hours")).tag(1)
                    Text(localized("7 days")).tag(7)
                    Text(localized("30 days")).tag(30)
                }
                .onChange(of: days) { history.prune() }
                if controller.lastText != nil {
                    Button(localized("Forget Last Dictation")) { controller.forgetLast() }
                        .help(localized("The last dictation stays in memory until you forget it or quit Sermo."))
                }
                if controller.canRetry {
                    Button(localized("Discard Pending Audio")) { controller.discardRetry() }
                        .help(localized("Sermo discards the audio after five minutes or when you start another dictation."))
                }
                if history.failure {
                    Text(localized("Couldn’t update history on this Mac.")).foregroundStyle(.orange)
                }
            } header: { Text(localized("Privacy")) } footer: {
                Text(days == 0
                     ? localized("The last dictation stays in memory until you forget it or quit Sermo.")
                     : localized("Sermo keeps up to 200 transcripts and deletes them when they expire."))
            }
            if days > 0 {
                Section {
                    if history.items.isEmpty {
                        ContentUnavailableView(localized("No dictations yet"), systemImage: "waveform")
                    } else {
                        HStack {
                            TextField(localized("Search dictations"), text: $query).textFieldStyle(.roundedBorder)
                            Button(localized("Clear All…"), role: .destructive) { confirmClear = true }
                        }
                        if filtered.isEmpty { Text(localized("No matches")).foregroundStyle(.secondary) }
                        ForEach(filtered) { item in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(item.text).textSelection(.enabled)
                                HStack {
                                    Text(item.date, format: .dateTime.day().month().hour().minute())
                                    Text("· \(item.seconds, specifier: "%.1f") s")
                                    Spacer()
                                    Button(copied == item.id ? localized("Copied") : localized("Copy")) {
                                        NSPasteboard.general.clearContents()
                                        NSPasteboard.general.setString(item.text, forType: .string)
                                        copied = item.id
                                    }
                                    Button(localized("Delete"), role: .destructive) { history.remove(item) }
                                }
                                .buttonStyle(.borderless).font(.caption).foregroundStyle(.secondary)
                            }.padding(.vertical, 4)
                        }
                    }
                } header: { Text(localized("Recent dictations")) }
            }
        }
        .formStyle(.grouped)
        .onAppear { history.prune() }
        .confirmationDialog(localized("Clear all dictation history on this Mac?"), isPresented: $confirmClear) {
            Button(localized("Clear History"), role: .destructive) { history.clear(); controller.forgetLast() }
            Button(localized("Cancel"), role: .cancel) {}
        }
    }
}
