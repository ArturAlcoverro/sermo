import SwiftUI

@main
struct SermoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var state = AppState.shared

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(state: state)
        } label: {
            Image(systemName: menuBarIcon)
        }
    }

    private var menuBarIcon: String {
        switch state.phase {
        case .recording: return "waveform.circle.fill"
        case .transcribing, .correcting: return "ellipsis.circle"
        default: return "waveform"
        }
    }
}

private struct MenuBarContent: View {
    @ObservedObject var state: AppState

    var body: some View {
        Text(statusText)
        Divider()
        Button(state.phase == .recording ? "Terminar dictado" : "Empezar dictado") {
            DictationController.shared.toggleFromMenu()
        }
        .disabled(!state.speechStatus.isReady || state.phase == .transcribing || state.phase == .correcting)
        if let last = HistoryStore.shared.items.first {
            Button("Copiar el último dictado") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(last.finalText, forType: .string)
            }
        }
        Divider()
        Button("Ajustes…") { AppDelegate.shared?.showSettings() }
            .keyboardShortcut(",")
        Button("Salir de Sermo") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private var statusText: String {
        switch state.speechStatus {
        case .ready:
            switch state.correctorStatus {
            case .loading: return "Listo · cargando corrector…"
            case .failed: return "Listo · corrector con error"
            default: return "Listo para dictar"
            }
        case .loading(_, let message): return message
        case .failed: return "Error cargando el modelo de voz"
        default: return "Preparando…"
        }
    }
}
