import Foundation

/// Claves de UserDefaults. Las vistas las usan con @AppStorage y el resto del código
/// lee una instantánea con `Preferences.current`.
enum PrefKey {
    static let sttModel = "sttModel"
    static let language = "language"
    static let correctionEnabled = "correctionEnabled"
    static let correctionBackend = "correctionBackend"
    static let mlxModelId = "mlxModelId"
    static let openAIBaseURL = "openAIBaseURL"
    static let openAIModel = "openAIModel"
    static let correctionPrompt = "correctionPrompt"
    /// Formato antiguo: una palabra por línea. Solo se lee para migrarlo a `dictionaryTerms`.
    static let dictionary = "dictionary"
    static let dictionaryTerms = "dictionaryTerms"
    static let outputMode = "outputMode"
    static let restoreClipboard = "restoreClipboard"
    static let useFnKey = "useFnKey"
    static let playSounds = "playSounds"
    static let didShowOnboarding = "didShowOnboarding"
}

enum CorrectionBackend: String, CaseIterable, Identifiable {
    case mlx
    case openAICompatible

    var id: String { rawValue }
    var title: String {
        switch self {
        case .mlx: return "MLX (integrado)"
        case .openAICompatible: return "Servidor local (Ollama, LM Studio, llama.cpp)"
        }
    }
}

enum OutputMode: String, CaseIterable, Identifiable {
    case paste
    case clipboard

    var id: String { rawValue }
    var title: String {
        switch self {
        case .paste: return "Pegar en la app activa"
        case .clipboard: return "Solo copiar al portapapeles"
        }
    }
}

struct Preferences {
    var sttModel: String
    var language: String
    var correctionEnabled: Bool
    var correctionBackend: CorrectionBackend
    var mlxModelId: String
    var openAIBaseURL: String
    var openAIModel: String
    var correctionPrompt: String
    var dictionary: [DictionaryTerm]
    var outputMode: OutputMode
    var restoreClipboard: Bool
    var useFnKey: Bool
    var playSounds: Bool

    static let defaults: [String: Any] = [
        PrefKey.sttModel: SpeechModelOption.parakeetV3.rawValue,
        PrefKey.language: "auto",
        PrefKey.correctionEnabled: true,
        PrefKey.correctionBackend: CorrectionBackend.mlx.rawValue,
        PrefKey.mlxModelId: LLMPreset.defaultModelId,
        PrefKey.openAIBaseURL: "http://localhost:11434/v1",
        PrefKey.openAIModel: "qwen3.5:0.8b",
        PrefKey.correctionPrompt: CorrectionPrompt.defaultSystemPrompt,
        PrefKey.dictionary: "",
        PrefKey.outputMode: OutputMode.paste.rawValue,
        PrefKey.restoreClipboard: true,
        PrefKey.useFnKey: false,
        PrefKey.playSounds: true,
    ]

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: defaults)
    }

    static var current: Preferences {
        let d = UserDefaults.standard
        return Preferences(
            sttModel: d.string(forKey: PrefKey.sttModel) ?? SpeechModelOption.parakeetV3.rawValue,
            language: d.string(forKey: PrefKey.language) ?? "auto",
            correctionEnabled: d.bool(forKey: PrefKey.correctionEnabled),
            correctionBackend: CorrectionBackend(rawValue: d.string(forKey: PrefKey.correctionBackend) ?? "") ?? .mlx,
            mlxModelId: (d.string(forKey: PrefKey.mlxModelId) ?? LLMPreset.defaultModelId)
                .trimmingCharacters(in: .whitespacesAndNewlines),
            openAIBaseURL: d.string(forKey: PrefKey.openAIBaseURL) ?? "",
            openAIModel: d.string(forKey: PrefKey.openAIModel) ?? "",
            correctionPrompt: d.string(forKey: PrefKey.correctionPrompt) ?? CorrectionPrompt.defaultSystemPrompt,
            dictionary: PersonalDictionary.load(from: d),
            outputMode: OutputMode(rawValue: d.string(forKey: PrefKey.outputMode) ?? "") ?? .paste,
            restoreClipboard: d.bool(forKey: PrefKey.restoreClipboard),
            useFnKey: d.bool(forKey: PrefKey.useFnKey),
            playSounds: d.bool(forKey: PrefKey.playSounds)
        )
    }
}
