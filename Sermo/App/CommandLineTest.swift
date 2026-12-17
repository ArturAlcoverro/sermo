import FluidAudio
import Foundation

/// Modo de prueba sin interfaz: transcribe y corrige un archivo de audio con la configuración actual.
///
///     Sermo.app/Contents/MacOS/Sermo --transcribe audio1.wav [audio2.wav …]
enum CommandLineTest {
    @MainActor
    static func run(paths: [String]) async {
        guard !paths.isEmpty, paths.allSatisfy({ FileManager.default.fileExists(atPath: $0) }) else {
            log("Uso: Sermo --transcribe <archivo de audio> [más archivos…]")
            exit(2)
        }
        let prefs = Preferences.current
        do {
            let option = SpeechModelOption(rawValue: prefs.sttModel) ?? .parakeetV3
            let speech = ParakeetEngine(option: option)
            var t = Date()
            try await speech.load { _, message in log("  [voz] \(message)") }
            log("Modelo de voz listo en \(ms(since: t)) ms")

            var corrector: TextCorrector?
            if prefs.correctionEnabled {
                let engine: TextCorrector = switch prefs.correctionBackend {
                case .mlx: MLXCorrector(modelId: prefs.mlxModelId)
                case .openAICompatible: OpenAICompatibleCorrector(baseURL: prefs.openAIBaseURL, model: prefs.openAIModel)
                }
                t = Date()
                try await engine.load { _, message in log("  [llm] \(message)") }
                log("Corrector listo en \(ms(since: t)) ms")
                corrector = engine
            }

            let pipeline = DictationPipeline(speech: speech, corrector: corrector, prefs: prefs)
            for path in paths {
                let samples = try AudioConverter().resampleAudioFile(URL(fileURLWithPath: path))
                let output = try await pipeline.run(samples)
                print("\n\((path as NSString).lastPathComponent) · \(String(format: "%.1f", Double(samples.count) / 16_000)) s de audio · STT \(output.transcriptionMs) ms · LLM \(output.correctionMs.map { "\($0) ms" } ?? "—")\(output.correctionFallback ? " (descartado)" : "")")
                print("  RAW:   \(output.rawText)")
                print("  FINAL: \(output.finalText)")
            }
            exit(0)
        } catch {
            log("Error: \(error.localizedDescription)")
            exit(1)
        }
    }

    nonisolated private static func log(_ message: String) {
        FileHandle.standardError.write(Data((message + "\n").utf8))
    }

    private static func ms(since date: Date) -> Int {
        Int(Date().timeIntervalSince(date) * 1000)
    }
}
