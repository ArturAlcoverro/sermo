import SwiftUI

enum SettingsSection: String, CaseIterable, Identifiable {
    case general, models, dictionary, history

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .models: return "Modelos"
        case .dictionary: return "Diccionario"
        case .history: return "Historial"
        }
    }

    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .models: return "cpu"
        case .dictionary: return "character.book.closed"
        case .history: return "clock.arrow.circlepath"
        }
    }
}

struct SettingsView: View {
    @State private var selection: SettingsSection? = .general

    var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases, selection: $selection) { section in
                Label(section.title, systemImage: section.icon).tag(section)
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 180, max: 220)
        } detail: {
            Group {
                switch selection ?? .general {
                case .general: GeneralSettingsView()
                case .models: ModelsSettingsView()
                case .dictionary: DictionarySettingsView()
                case .history: HistoryView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(minWidth: 760, minHeight: 540)
    }
}

/// Fila que muestra el estado de carga de un modelo.
struct ModelStatusView: View {
    let status: ModelStatus

    var body: some View {
        switch status {
        case .ready:
            Label("Listo", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .disabled:
            Label("Desactivado", systemImage: "minus.circle")
                .foregroundStyle(.secondary)
        case .notLoaded:
            Label("Sin cargar", systemImage: "circle.dashed")
                .foregroundStyle(.secondary)
        case .loading(let fraction, let message):
            VStack(alignment: .leading, spacing: 4) {
                Text(message).foregroundStyle(.secondary)
                if let fraction {
                    ProgressView(value: fraction)
                } else {
                    ProgressView().progressViewStyle(.linear)
                }
            }
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .textSelection(.enabled)
        }
    }
}
