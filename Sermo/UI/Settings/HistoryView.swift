import AppKit
import SwiftUI

struct HistoryView: View {
    @ObservedObject private var history = HistoryStore.shared

    var body: some View {
        VStack(spacing: 0) {
            if history.items.isEmpty {
                ContentUnavailableView(
                    "Sin dictados todavía",
                    systemImage: "waveform",
                    description: Text("Pulsa el atajo y habla. Aquí verás lo que hayas dictado.")
                )
            } else {
                List(history.items) { item in
                    HistoryRow(item: item)
                }
                .listStyle(.inset)
                HStack {
                    Text("\(history.items.count) dictados").foregroundStyle(.secondary)
                    Spacer()
                    Button("Borrar historial", role: .destructive) { history.clear() }
                }
                .padding(12)
            }
        }
    }
}

private struct HistoryRow: View {
    let item: HistoryItem
    @State private var showRaw = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Text(item.finalText)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(item.finalText, forType: .string)
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .help("Copiar")
            }
            HStack(spacing: 8) {
                Text(item.date, format: .dateTime.day().month().hour().minute())
                Text("·")
                Text(String(format: "%.1f s de audio", item.audioSeconds))
                Text("·")
                Text("STT \(item.transcriptionMs) ms")
                if let llm = item.correctionMs {
                    Text("· LLM \(llm) ms")
                }
                if item.rawText != item.finalText {
                    Button(showRaw ? "Ocultar original" : "Ver original") { showRaw.toggle() }
                        .buttonStyle(.link)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            if showRaw {
                Text(item.rawText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .padding(.vertical, 4)
    }
}
