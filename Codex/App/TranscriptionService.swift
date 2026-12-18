import Foundation
import Combine

enum LocalFailure: LocalizedError, Equatable {
    case missing(SpeechModelOption), load(SpeechModelOption), recognition, changed

    var errorDescription: String? {
        switch self {
        case .missing(let model): localized("Download \(model.title) or choose a different model in Settings → General.")
        case .load(let model): localized("Couldn’t load \(model.title). Check the model in Settings → General.")
        case .recognition: localized("The local model couldn’t transcribe your recording. Retry from the menu bar.")
        case .changed: localized("The engine changed. Your audio is still on this Mac.")
        }
    }
}

/// Una preparación compartida entre Ajustes y el primer dictado. La rama de ChatGPT
/// nunca carga pesos, y la rama local solo abre archivos ya instalados.
@MainActor
final class TranscriptionService: ObservableObject {
    static let shared = TranscriptionService()

    enum Status: Equatable {
        case idle, loading, ready, failed(LocalFailure)
    }

    @Published private(set) var choice: EngineChoice
    @Published private(set) var status = Status.idle
    @Published private var warning: String.LocalizationValue?
    var correctionWarning: String? { warning.map(localized) }
    private var preparation: Task<LocalModels, Error>?
    private var revision = 0

    init(choice: EngineChoice = .load()) { self.choice = choice }

    var setupError: Error? {
        if choice.source == .chatGPT { return CodexASR.bundled.setupError }
        if case .failed(let reason) = status { return reason }
        if status == .idle && !ModelStorage.isDownloaded(.speech(choice.model)) {
            return LocalFailure.missing(choice.model)
        }
        return nil
    }

    func select(_ next: EngineChoice) {
        guard !AppState.shared.phase.isBusy, next != choice else { return }
        let reload = choice.source != next.source || choice.model != next.model || choice.corrector != next.corrector
        choice = next
        next.save()
        if reload { prepare() }
    }

    func changeSource(_ source: TranscriptionSource) {
        var next = choice
        next.source = source
        if source == .local, !ModelStorage.isDownloaded(.speech(next.model)),
           let first = SpeechModelOption.allCases.first(where: { ModelStorage.isDownloaded(.speech($0)) }) {
            next.model = first
        }
        select(next)
    }

    func prepare() {
        revision += 1
        let current = revision
        preparation?.cancel()
        preparation = nil
        warning = nil
        status = .idle
        guard choice.source == .local else { return }
        let model = choice.model
        let correction = choice.corrector
        guard ModelStorage.isDownloaded(.speech(model)) else {
            status = .failed(.missing(model))
            return
        }
        status = .loading
        preparation = Task { [weak self] in
            do {
                let models = try await LocalModels.load(model: model, corrector: correction)
                try Task.checkCancellation()
                if self?.revision == current {
                    self?.status = .ready
                    if correction != nil && models.corrector == nil {
                        self?.warning = "Text cleanup is unavailable. Sermo will use the Parakeet transcript."
                    }
                }
                return models
            } catch {
                if self?.revision == current { self?.status = .failed(error as? LocalFailure ?? .load(model)) }
                throw error
            }
        }
    }

    func transcribe(_ samples: [Int16], with selected: EngineChoice, prefs: Preferences,
                    onCorrecting: @MainActor () -> Void = {}) async throws -> String {
        guard selected == choice else { throw LocalFailure.changed }
        let text = try await selected.transcribe(samples, cloud: {
            try await CodexASR.bundled.transcribe(samples, language: prefs.language)
        }, local: {
            if preparation == nil { prepare() }
            guard let task = preparation else { throw LocalFailure.missing(selected.model) }
            let models = try await task.value
            try Task.checkCancellation()
            let raw = try await models.recognize(samples, language: selected.localLanguage)
            try Task.checkCancellation()
            guard let corrector = models.corrector, !raw.isEmpty else { return raw }
            onCorrecting()
            let prompt = CorrectionPrompt.systemPrompt(base: CorrectionPrompt.defaultSystemPrompt,
                                                       dictionary: prefs.dictionary)
            do {
                let output = try await corrector.correct(raw, systemPrompt: prompt)
                try Task.checkCancellation()
                return CorrectionPrompt.sanitize(output, original: raw) ?? raw
            } catch {
                try Task.checkCancellation()
                warning = "Text cleanup failed. Sermo kept the Parakeet transcript."
                return raw
            }
        })
        return prefs.format(text)
    }
}

private struct LocalModels: Sendable {
    let speech: ParakeetEngine
    let corrector: MLXCorrector?

    static func load(model: SpeechModelOption, corrector id: String?) async throws -> Self {
        try Task.checkCancellation()
        let speech = ParakeetEngine(option: model)
        do {
            try await speech.load { _, _ in }
        } catch {
            try Task.checkCancellation()
            throw LocalFailure.load(model)
        }
        try Task.checkCancellation()
        if let id {
            let corrector = MLXCorrector(modelId: id)
            do {
                try await corrector.load { _, _ in }
                return Self(speech: speech, corrector: corrector)
            } catch { try Task.checkCancellation() }
        }
        return Self(speech: speech, corrector: nil)
    }

    func recognize(_ samples: [Int16], language: String?) async throws -> String {
        do {
            return try await speech.transcribe(samples.map { Float($0) / 32768 }, languageCode: language)
        } catch {
            try Task.checkCancellation()
            throw LocalFailure.recognition
        }
    }
}
