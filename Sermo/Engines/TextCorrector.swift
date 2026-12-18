import Foundation

/// LLM que limpia la transcripción. Implementaciones: MLX en proceso, o cualquier servidor
/// local compatible con la API de OpenAI (Ollama, LM Studio, llama.cpp `llama-server`, mlx_lm.server…).
protocol TextCorrector: Sendable {
    var displayName: String { get }
    func load(progress: @escaping LoadProgress) async throws
    func correct(_ text: String, systemPrompt: String) async throws -> String
    func unload() async
}

/// Estimación generosa de tokens de salida: la corrección nunca debería ser mucho más larga.
func maxCorrectionTokens(for text: String) -> Int {
    min(4096, text.count / 2 + 128)
}

struct OpenAICompatibleCorrector: TextCorrector {
    let baseURL: String
    let model: String

    var displayName: String { "\(model) @ \(baseURL)" }

    private var endpoint: URL? {
        var base = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        return URL(string: base + "/chat/completions")
    }

    func load(progress: @escaping LoadProgress) async throws {
        progress(nil, localized("Checking server…"))
        _ = try await correct("hola", systemPrompt: "Repite el texto tal cual.")
    }

    func correct(_ text: String, systemPrompt: String) async throws -> String {
        guard let endpoint else { throw EngineError.badResponse(localized("Invalid URL “\(baseURL)”")) }
        var request = URLRequest(url: endpoint, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "model": model,
            "temperature": 0,
            "stream": false,
            "max_tokens": maxCorrectionTokens(for: text),
            "messages": CorrectionPrompt.messages(system: systemPrompt, transcript: text)
                .map { ["role": $0.role, "content": $0.content] },
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let detail = String(data: data, encoding: .utf8) ?? ""
            throw EngineError.badResponse("HTTP \((response as? HTTPURLResponse)?.statusCode ?? 0) \(detail.prefix(200))")
        }
        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let choices = json["choices"] as? [[String: Any]],
            let message = choices.first?["message"] as? [String: Any],
            let content = message["content"] as? String
        else {
            throw EngineError.badResponse(String(data: data, encoding: .utf8)?.prefix(200).description ?? "")
        }
        return content
    }

    func unload() async {}
}
