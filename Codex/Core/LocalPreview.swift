import AVFoundation
import Speech

/// Borrador efímero. Solo usa idiomas ya instalados, sin descargas ni peticiones de red.
enum LocalPreview {
    static let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(PCM.rate),
                                     channels: 1, interleaved: false)!

    static func run(localeID: String, stream: AsyncStream<AnalyzerInput>,
                    update: @escaping @MainActor (String) -> Void) async throws {
        guard SpeechTranscriber.isAvailable,
              let locale = await SpeechTranscriber.installedLocales.first(where: { $0.identifier == localeID })
        else { return }
        let transcriber = SpeechTranscriber(locale: locale, preset: .progressiveTranscription)
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        try Task.checkCancellation()
        try await withTaskCancellationHandler {
            let results = Task {
                var confirmed = ""
                for try await result in transcriber.results {
                    try Task.checkCancellation()
                    let text = confirmed + String(result.text.characters)
                    if result.isFinal { confirmed = String(text.suffix(1600)) }
                    await update(String(text.suffix(1600)))
                }
            }
            defer { results.cancel() }
            do {
                try await analyzer.start(inputSequence: stream)
                // El final del flujo se señala al detener el dictado. La interfaz nunca espera
                // al borrador para pedir la transcripción definitiva.
                try await analyzer.finalizeAndFinishThroughEndOfInput()
                try await results.value
            } catch {
                await analyzer.cancelAndFinishNow()
                throw error
            }
        } onCancel: {
            Task { await analyzer.cancelAndFinishNow() }
        }
    }
}
