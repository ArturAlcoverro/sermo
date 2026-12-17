import Foundation

/// Carga y mantiene en memoria los modelos elegidos en Ajustes. `apply()` es idempotente:
/// solo recarga lo que haya cambiado.
@MainActor
final class ModelManager {
    static let shared = ModelManager()

    private let state = AppState.shared
    private(set) var speech: SpeechToTextEngine?
    private(set) var corrector: TextCorrector?

    private var speechKey: String?
    private var correctorKey: String?
    private var speechTask: Task<Void, Never>?
    private var correctorTask: Task<Void, Never>?

    func apply(_ prefs: Preferences = .current, force: Bool = false) {
        applySpeech(prefs, force: force)
        applyCorrector(prefs, force: force)
    }

    private func applySpeech(_ prefs: Preferences, force: Bool) {
        let key = prefs.sttModel
        guard force || key != speechKey else { return }
        speechKey = key
        speechTask?.cancel()

        let option = SpeechModelOption(rawValue: key) ?? .parakeetV3
        let engine = ParakeetEngine(option: option)
        let previous = speech
        speech = nil
        state.speechStatus = .loading(fraction: nil, message: "Preparando…")

        speechTask = Task {
            await previous?.unload()
            do {
                try await engine.load(progress: Self.progressReporter { [weak self] status in
                    guard self?.speechKey == key else { return }
                    self?.state.speechStatus = status
                })
                guard !Task.isCancelled, speechKey == key else { return }
                speech = engine
                state.speechStatus = .ready
            } catch {
                guard speechKey == key else { return }
                state.speechStatus = .failed(error.localizedDescription)
            }
        }
    }

    private func applyCorrector(_ prefs: Preferences, force: Bool) {
        let key: String
        if !prefs.correctionEnabled {
            key = "off"
        } else {
            switch prefs.correctionBackend {
            case .mlx: key = "mlx|\(prefs.mlxModelId)"
            case .openAICompatible: key = "openai|\(prefs.openAIBaseURL)|\(prefs.openAIModel)"
            }
        }
        guard force || key != correctorKey else { return }
        correctorKey = key
        correctorTask?.cancel()

        let previous = corrector
        corrector = nil
        guard prefs.correctionEnabled else {
            state.correctorStatus = .disabled
            Task { await previous?.unload() }
            return
        }

        let engine: TextCorrector = switch prefs.correctionBackend {
        case .mlx: MLXCorrector(modelId: prefs.mlxModelId)
        case .openAICompatible: OpenAICompatibleCorrector(baseURL: prefs.openAIBaseURL, model: prefs.openAIModel)
        }
        state.correctorStatus = .loading(fraction: nil, message: "Preparando…")

        correctorTask = Task {
            await previous?.unload()
            do {
                try await engine.load(progress: Self.progressReporter { [weak self] status in
                    guard self?.correctorKey == key else { return }
                    self?.state.correctorStatus = status
                })
                guard !Task.isCancelled, correctorKey == key else { return }
                corrector = engine
                state.correctorStatus = .ready
            } catch {
                guard correctorKey == key else { return }
                state.correctorStatus = .failed(error.localizedDescription)
            }
        }
    }

    /// Convierte callbacks de progreso (en cualquier hilo) en actualizaciones de estado en el main actor.
    private static func progressReporter(
        _ update: @escaping @MainActor (ModelStatus) -> Void
    ) -> LoadProgress {
        { fraction, message in
            Task { @MainActor in update(.loading(fraction: fraction, message: message)) }
        }
    }
}
