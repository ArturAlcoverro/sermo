import Foundation

/// Modelos de voz a texto disponibles. Todos son variantes de Parakeet TDT ejecutadas con
/// FluidAudio sobre CoreML (Neural Engine). Añadir otro motor = implementar `SpeechToTextEngine`.
enum SpeechModelOption: String, CaseIterable, Identifiable {
    case parakeetV3 = "parakeet-tdt-0.6b-v3"
    case parakeetUltra = "parakeet-ultra"
    case parakeetRedux = "parakeet-redux"
    case parakeetV2 = "parakeet-tdt-0.6b-v2"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .parakeetV3: return "Parakeet TDT 0.6B v3"
        case .parakeetUltra: return "Parakeet Ultra"
        case .parakeetRedux: return "Parakeet Redux"
        case .parakeetV2: return "Parakeet TDT 0.6B v2"
        }
    }

    var subtitle: String {
        switch self {
        case .parakeetV3: return localized("Multilingual · About 480 MB")
        case .parakeetUltra: return localized("Multilingual · High accuracy")
        case .parakeetRedux: return localized("Multilingual · Lightweight · About 220 MB")
        case .parakeetV2: return localized("English only")
        }
    }
}

/// Idiomas que se pueden fijar como pista para Parakeet (filtra tokens de otros alfabetos).
/// "auto" deja que el modelo lo detecte, que suele ser lo mejor si mezclas idiomas.
enum DictationLanguage {
    static let codes = ["auto", "en", "es", "fr", "de", "it", "pt", "nl"]
    static var options: [(code: String, name: String)] {
        let interface = AppLanguage.load()
        return codes.map { ($0, interface.languageName($0)) }
    }
}

/// Modelos MLX sugeridos para la corrección. Se puede escribir cualquier repo de
/// Hugging Face en formato MLX (normalmente `mlx-community/...`).
struct LLMPreset: Identifiable, Hashable {
    let id: String
    let name: String
    let note: String

    static let defaultModelId = "mlx-community/Qwen3.5-0.8B-MLX-4bit"

    static var all: [LLMPreset] {
        [
            LLMPreset(id: defaultModelId, name: "Qwen3.5 0.8B (4-bit)", note: localized("~600 MB. Very fast.")),
            LLMPreset(id: "mlx-community/Qwen3.5-2B-4bit", name: "Qwen3.5 2B (4-bit)", note: localized("~1.5 GB. Higher quality.")),
            LLMPreset(id: "mlx-community/Qwen3-1.7B-4bit", name: "Qwen3 1.7B (4-bit)", note: "~1 GB."),
            LLMPreset(id: "mlx-community/gemma-3-1b-it-qat-4bit", name: "Gemma 3 1B QAT (4-bit)", note: "~700 MB."),
            LLMPreset(id: "mlx-community/Llama-3.2-1B-Instruct-4bit", name: "Llama 3.2 1B (4-bit)", note: "~700 MB."),
        ]
    }
}
