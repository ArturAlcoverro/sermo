import AVFoundation
import Foundation
import Speech

/// Reproduce la cadencia del micrófono con una frase sintetizada, sin conexión ni grabación.
@main
struct LiveCheck {
    @MainActor static func main() async throws {
        let languages = DraftLanguages.shared
        await languages.refresh()
        precondition(languages.loaded && languages.installed.isDisjoint(with: languages.available))
        let samples = [("en_US", "voice.wav", "office"), ("es_ES", "voz.wav", "oficina")]
        let installed = samples.filter { languages.installed.contains($0.0) }
        guard !installed.isEmpty else {
            print("Install English (US) or Spanish (Spain) under Voice & Language → Draft language.")
            exit(1)
        }
        for (locale, filename, expected) in installed {
            print("✓ \(locale)")
            try await check(locale: locale, filename: filename, expected: expected)
        }
    }

    @MainActor private static func check(locale: String, filename: String, expected: String) async throws {
        let file = try AVAudioFile(forReading: URL(fileURLWithPath: "build/Codex/\(filename)"))
        let converter = AVAudioConverter(from: file.processingFormat, to: LocalPreview.format)!
        let (stream, sink) = AsyncStream<AnalyzerInput>.makeStream(bufferingPolicy: .bufferingNewest(160))
        var partials = 0
        var latest = ""
        let start = Date()
        let preview = Task {
            try await LocalPreview.run(localeID: locale, stream: stream) { text in
                if partials == 0 { print("Primer borrador en \(Int(-start.timeIntervalSinceNow * 1000)) ms") }
                partials += 1
                latest = text
            }
        }
        let block = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 1024)!
        while file.framePosition < file.length {
            try file.read(into: block)
            guard let output = Recorder.convert(block, with: converter) else { throw TranscriptionError.audio }
            sink.yield(AnalyzerInput(buffer: output))
            try await Task.sleep(for: .milliseconds(21))
        }
        print("Resultados antes de terminar el audio: \(partials)")
        let live = partials > 0
        sink.finish()
        try await preview.value
        print(latest)
        guard live, latest.localizedCaseInsensitiveContains(expected) else { throw TranscriptionError.silent }
    }
}
