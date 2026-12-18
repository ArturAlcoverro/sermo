import AVFoundation
import Combine
import Speech

/// Borrador efímero. Solo usa idiomas ya instalados, sin descargas ni peticiones de red.
enum LocalPreview {
    static let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(PCM.rate),
                                     channels: 1, interleaved: false)!

    static func transcriber(for locale: Locale) -> SpeechTranscriber {
        SpeechTranscriber(locale: locale, preset: .progressiveTranscription)
    }

    static func run(localeID: String, stream: AsyncStream<AnalyzerInput>,
                    update: @escaping @MainActor (String) -> Void) async throws {
        guard SpeechTranscriber.isAvailable,
              let locale = await SpeechTranscriber.installedLocales.first(where: { $0.identifier == localeID })
        else { return }
        let transcriber = transcriber(for: locale)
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

/// Ajustes puede instalar idiomas de Apple bajo demanda. La grabación solo lee
/// los que ya están en el Mac, incluso si hay una descarga en curso.
@MainActor
final class DraftLanguages: ObservableObject {
    static let shared = DraftLanguages()

    @Published private(set) var installed = Set<String>()
    @Published private(set) var available = Set<String>()
    @Published private(set) var loaded = false
    @Published private(set) var downloading: String?
    @Published private(set) var failure: String?
    private var revision = 0

    func refresh() async {
        revision += 1
        let request = revision
        let supported = await SpeechTranscriber.supportedLocales
        let present = await SpeechTranscriber.installedLocales
        guard request == revision, !Task.isCancelled else { return }
        installed = Set(present.map(\.identifier))
        available = Set(supported.map(\.identifier)).subtracting(installed)
        loaded = true
    }

    func download(_ code: String) {
        guard downloading == nil, available.contains(code) else { return }
        downloading = code
        failure = nil
        Task {
            defer { downloading = nil }
            do {
                let module = LocalPreview.transcriber(for: Locale(identifier: code))
                let request = try await AssetInventory.assetInstallationRequest(supporting: [module])
                try await request?.downloadAndInstall()
                await refresh()
                if !installed.contains(code) { failure = code }
            } catch {
                failure = code
            }
        }
    }
}
