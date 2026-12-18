import Foundation
import HuggingFace
import MLX
import MLXLLM
import MLXLMCommon
import Tokenizers

/// Corrector que ejecuta un LLM con MLX dentro de la propia app (GPU de Apple Silicon).
/// Acepta cualquier repo de Hugging Face en formato MLX cuya arquitectura soporte MLXLLM
/// (Qwen, Gemma, Llama, Phi, Mistral, SmolLM…).
actor MLXCorrector: TextCorrector {
    nonisolated let modelId: String
    nonisolated var displayName: String { modelId }
    private var container: ModelContainer?

    init(modelId: String) {
        self.modelId = modelId
    }

    func load(progress: @escaping LoadProgress) async throws {
        if container != nil { return }
        // Deja margen al resto del sistema: MLX guarda buffers en caché agresivamente.
        Memory.cacheLimit = 256 * 1024 * 1024

        progress(nil, localized("Preparing \(modelId)…"))
        guard let directory = ModelStorage.snapshot(for: modelId) else { throw EngineError.notLoaded }
        container = try await LLMModelFactory.shared.loadContainer(
            from: directory, using: TransformersTokenizerLoader())
        try Task.checkCancellation()
    }

    func correct(_ text: String, systemPrompt: String) async throws -> String {
        guard let container else { throw EngineError.notLoaded }
        var history: [Chat.Message] = CorrectionPrompt.messages(system: systemPrompt, transcript: text)
            .map { message in
                switch message.role {
                case "system": .system(message.content)
                case "assistant": .assistant(message.content)
                default: .user(message.content)
                }
            }
        let last = history.removeLast()
        let session = ChatSession(
            container,
            history: history,
            generateParameters: GenerateParameters(
                maxTokens: maxCorrectionTokens(for: text),
                temperature: 0
            ),
            additionalContext: ["enable_thinking": false]
        )
        return try await session.respond(to: last.content)
    }

    func unload() async {
        container = nil
        Memory.clearCache()
    }
}

// MARK: - Adaptadores Hugging Face → MLXLMCommon

/// Descarga repos de Hugging Face a la caché estándar (~/.cache/huggingface/hub).
/// Si el modelo ya está en disco no toca la red, así que funciona sin conexión.
private struct HubBridge: MLXLMCommon.Downloader {
    let client = HubClient()

    func download(
        id: String,
        revision: String?,
        matching patterns: [String],
        useLatest: Bool,
        progressHandler: @Sendable @escaping (Progress) -> Void
    ) async throws -> URL {
        guard let repo = Repo.ID(rawValue: id) else {
            throw EngineError.badResponse(localized("Invalid model ID “\(id)”"))
        }
        let revision = revision ?? "main"
        if !useLatest,
           let cached = try? await client.downloadSnapshot(
               of: repo, revision: revision, matching: patterns, localFilesOnly: true)
        {
            return cached
        }
        return try await client.downloadSnapshot(
            of: repo,
            revision: revision,
            matching: patterns,
            progressHandler: { @MainActor progress in progressHandler(progress) }
        )
    }
}

private struct TransformersTokenizerLoader: MLXLMCommon.TokenizerLoader {
    func load(from directory: URL) async throws -> any MLXLMCommon.Tokenizer {
        TokenizerBridge(upstream: try await AutoTokenizer.from(modelFolder: directory))
    }
}

private struct TokenizerBridge: MLXLMCommon.Tokenizer {
    let upstream: any Tokenizers.Tokenizer

    func encode(text: String, addSpecialTokens: Bool) -> [Int] {
        upstream.encode(text: text, addSpecialTokens: addSpecialTokens)
    }

    func decode(tokenIds: [Int], skipSpecialTokens: Bool) -> String {
        upstream.decode(tokens: tokenIds, skipSpecialTokens: skipSpecialTokens)
    }

    func convertTokenToId(_ token: String) -> Int? { upstream.convertTokenToId(token) }
    func convertIdToToken(_ id: Int) -> String? { upstream.convertIdToToken(id) }

    var bosToken: String? { upstream.bosToken }
    var eosToken: String? { upstream.eosToken }
    var unknownToken: String? { upstream.unknownToken }

    func applyChatTemplate(
        messages: [[String: any Sendable]],
        tools: [[String: any Sendable]]?,
        additionalContext: [String: any Sendable]?
    ) throws -> [Int] {
        do {
            return try upstream.applyChatTemplate(
                messages: messages, tools: tools, additionalContext: additionalContext)
        } catch Tokenizers.TokenizerError.missingChatTemplate {
            throw MLXLMCommon.TokenizerError.missingChatTemplate
        }
    }
}

extension MLXCorrector {
    /// Descarga el repo a la caché sin cargarlo en memoria (los mismos archivos que pide MLX al cargar).
    static func download(modelId: String, progress: @escaping @Sendable (Double) -> Void) async throws {
        _ = try await HubBridge().download(
            id: modelId,
            revision: nil,
            matching: ["*.safetensors", "*.json", "*.jinja"],
            useLatest: false
        ) { p in progress(p.fractionCompleted) }
    }
}
