import Foundation

enum TranscriptionSource: String, CaseIterable, Identifiable, Sendable {
    case chatGPT, local
    var id: String { rawValue }
    var title: String { self == .chatGPT ? "ChatGPT" : localized("On This Mac") }
    var icon: String { self == .chatGPT ? "cloud" : "laptopcomputer" }
}

/// La elección de motor se fija al empezar a grabar. Cambiar de modelo no cambia
/// las preferencias de idioma ni el corrector guardados para el otro modo.
struct EngineChoice: Equatable, Sendable {
    var source = TranscriptionSource.chatGPT
    var model = SpeechModelOption.parakeetV3
    var language = Preferences.defaultLanguage
    var corrector: String?

    private enum Key {
        static let source = "transcriptionSource"
        static let model = "sttModel"
        static let corrector = "localCorrector"
    }

    var name: String { source == .chatGPT ? "ChatGPT" : model.title }
    var localLanguage: String? {
        if model == .parakeetV2 { return nil } // v2 solo reconoce inglés.
        return language == "auto" ? nil : language
    }

    static func load(from settings: UserDefaults = .standard) -> Self {
        let savedSource = settings.string(forKey: Key.source)
        // No pasar al servicio remoto si un ajuste local deja de ser reconocible.
        let source = savedSource.map { TranscriptionSource(rawValue: $0) ?? .local } ?? .chatGPT
        let model = SpeechModelOption(rawValue: settings.string(forKey: Key.model) ?? "") ?? .parakeetV3
        let language = settings.string(forKey: PrefKey.localLanguage) ?? Preferences.defaultLanguage
        let corrector = settings.string(forKey: Key.corrector)
        return Self(source: source, model: model,
                    language: DictationLanguage.codes.contains(language) ? language : Preferences.defaultLanguage,
                    corrector: corrector?.isEmpty == false ? corrector : nil)
    }

    func save(to settings: UserDefaults = .standard) {
        settings.set(source.rawValue, forKey: Key.source)
        settings.set(model.rawValue, forKey: Key.model)
        settings.set(language, forKey: PrefKey.localLanguage)
        settings.set(corrector, forKey: Key.corrector)
    }

    func allowsRetry(from origin: TranscriptionSource) -> Bool {
        source == origin || source == .local
    }

    func transcribe(_ samples: [Int16], cloud: () async throws -> String,
                    local: () async throws -> String) async throws -> String {
        guard samples.count >= PCM.minimum else { throw TranscriptionError.tooShort }
        guard samples.contains(where: { $0.magnitude > 12 }) else { throw TranscriptionError.silent }
        try Task.checkCancellation()
        // Sin reenvío automático, incluso ante fallos de carga o de red.
        let text: String
        switch source {
        case .chatGPT: text = try await cloud()
        case .local: text = try await local()
        }
        try Task.checkCancellation()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TranscriptionError.silent }
        return trimmed
    }
}
