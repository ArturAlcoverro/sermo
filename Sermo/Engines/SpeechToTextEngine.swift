import FluidAudio
import Foundation

typealias LoadProgress = @Sendable (_ fraction: Double?, _ message: String) -> Void

/// Motor de voz a texto. Recibe audio mono a 16 kHz en Float32.
protocol SpeechToTextEngine: Sendable {
    var displayName: String { get }
    func load(progress: @escaping LoadProgress) async throws
    func transcribe(_ samples: [Float], languageCode: String?) async throws -> String
    func unload() async
}

/// Parakeet TDT vía FluidAudio (CoreML, se ejecuta en el Neural Engine).
actor ParakeetEngine: SpeechToTextEngine {
    nonisolated let displayName: String
    private let version: AsrModelVersion
    private var manager: AsrManager?

    init(option: SpeechModelOption) {
        displayName = option.title
        version = option.asrVersion
    }

    func load(progress: @escaping LoadProgress) async throws {
        if manager != nil { return }
        progress(nil, localized("Preparing \(displayName)…"))
        // Las descargas se hacen exclusivamente al pulsar «Descargar» en Ajustes.
        // Una caché incompleta no debe provocar una petición de red al dictar.
        let directory = AsrModels.defaultCacheDirectory(for: version)
        let models = try AsrModels.loadLocal(from: directory, version: version)
        try Task.checkCancellation()
        progress(nil, localized("Loading \(displayName) on the Neural Engine…"))
        let manager = AsrManager(config: .default)
        try await manager.loadModels(models)
        self.manager = manager
    }

    func transcribe(_ samples: [Float], languageCode: String?) async throws -> String {
        guard let manager else { throw EngineError.notLoaded }
        let language = languageCode.flatMap { Language(rawValue: $0) }
        var state = try TdtDecoderState(decoderLayers: await manager.decoderLayerCount)
        let result = try await manager.transcribe(samples, decoderState: &state, language: language)
        return result.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func unload() async {
        await manager?.cleanup()
        manager = nil
    }
}

extension SpeechModelOption {
    var asrVersion: AsrModelVersion {
        switch self {
        case .parakeetV3: .v3
        case .parakeetUltra: .ultra
        case .parakeetRedux: .redux
        case .parakeetV2: .v2
        }
    }
}

enum EngineError: LocalizedError {
    case notLoaded
    case badResponse(String)

    var errorDescription: String? {
        switch self {
        case .notLoaded: return localized("The model is not loaded.")
        case .badResponse(let detail): return localized("Unexpected model response (\(detail))")
        }
    }
}
