import Combine
import Foundation

enum DictationPhase: Equatable {
    case idle
    case recording
    case transcribing
    case correcting
    case done(pasted: Bool)
    case failed(String)

    var isBusy: Bool {
        switch self {
        case .recording, .transcribing, .correcting: return true
        default: return false
        }
    }
}

enum ModelStatus: Equatable {
    case notLoaded
    case disabled
    case loading(fraction: Double?, message: String)
    case ready
    case failed(String)

    var isReady: Bool { self == .ready }
}

/// Estado observable compartido por la UI (ajustes, barra de menús y overlay).
@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published var phase: DictationPhase = .idle
    /// Historial reciente del nivel de audio para dibujar la onda.
    @Published var levels: [Float] = Array(repeating: 0, count: AppState.levelCount)
    /// Texto del dictado en curso: la transcripción provisional mientras se graba y el resultado al terminar.
    @Published var liveText = ""
    /// Grabación en pausa: el micrófono sigue abierto pero el audio se descarta.
    @Published var isPaused = false
    @Published var speechStatus: ModelStatus = .notLoaded
    @Published var correctorStatus: ModelStatus = .notLoaded

    static let levelCount = 28

    func pushLevel(_ level: Float) {
        levels.removeFirst()
        levels.append(level)
    }

    func resetLevels() {
        levels = Array(repeating: 0, count: AppState.levelCount)
    }
}
