import Foundation
import AVFoundation
import Speech

/// Diagnóstico con un WAV de prueba. No toca el portapapeles, el historial ni el micrófono.
enum AudioCheck {
    @MainActor static func run(action: String, path: String?) async {
        guard let path else { exit(2) }
        do {
            let audio = try AVAudioFile(forReading: URL(fileURLWithPath: path), commonFormat: .pcmFormatInt16,
                                        interleaved: false)
            guard audio.processingFormat == LocalPreview.format, audio.length <= PCM.maximum,
                  audio.length > 0 else { throw TranscriptionError.audio }
            var samples = [Int16]()
            let (stream, sink) = AsyncStream<AnalyzerInput>.makeStream()
            while audio.framePosition < audio.length {
                guard let buffer = AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: 1600)
                else { throw TranscriptionError.audio }
                try audio.read(into: buffer)
                guard buffer.frameLength > 0, let data = buffer.int16ChannelData?[0]
                else { throw TranscriptionError.audio }
                if action == "--preview" {
                    sink.yield(AnalyzerInput(buffer: buffer))
                } else {
                    samples.append(contentsOf: UnsafeBufferPointer(start: data, count: Int(buffer.frameLength)))
                }
            }
            sink.finish()
            let prefs = Preferences()
            if action == "--preview" {
                var received = false
                try await LocalPreview.run(localeID: prefs.previewLanguage, stream: stream) {
                    received = true
                    print($0)
                }
                if !received { throw TranscriptionError.silent }
            } else {
                var choice = EngineChoice.load()
                if action == "--local" || action == "--local-correct" {
                    choice.source = .local
                    choice.model = .parakeetV3
                    choice.corrector = action == "--local-correct" ? LLMPreset.defaultModelId : nil
                }
                let service = TranscriptionService(choice: choice)
                service.prepare()
                let result = try await service.transcribe(samples, with: choice, prefs: prefs)
                if action == "--local-correct", let warning = service.correctionWarning {
                    FileHandle.standardError.write(Data((warning + "\n").utf8))
                    exit(1)
                }
                print(result)
            }
            exit(0)
        } catch {
            FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
            exit(1)
        }
    }
}
