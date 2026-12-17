import AVFoundation
import Foundation

/// Graba el micrófono y lo convierte al vuelo a mono 16 kHz Float32 (lo que espera Parakeet).
final class AudioRecorder {
    static let sampleRate: Double = 16_000

    /// Nivel de audio normalizado (0…1), llamado en el hilo principal ~30 veces por segundo.
    var onLevel: ((Float) -> Void)?

    private let engine = AVAudioEngine()
    private let targetFormat = AVAudioFormat(
        commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false)!
    private var converter: AVAudioConverter?
    private let lock = NSLock()
    private var samples: [Float] = []
    private var paused = false
    private var lastLevelTime: CFAbsoluteTime = 0

    private(set) var isRecording = false

    func start() throws {
        guard !isRecording else { return }
        lock.withLock {
            samples.removeAll(keepingCapacity: true)
            paused = false
        }

        let input = engine.inputNode
        let inputFormat = input.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw RecorderError.noInputDevice
        }
        converter = AVAudioConverter(from: inputFormat, to: targetFormat)

        input.installTap(onBus: 0, bufferSize: 2048, format: inputFormat) { [weak self] buffer, _ in
            self?.process(buffer)
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw error
        }
        isRecording = true
    }

    /// Detiene la grabación y devuelve las muestras a 16 kHz.
    func stop() -> [Float] {
        guard isRecording else { return [] }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isRecording = false
        return lock.withLock { samples }
    }

    /// En pausa se descarta el audio que llega, sin cerrar el micrófono.
    func setPaused(_ value: Bool) {
        lock.withLock { paused = value }
    }

    /// Copia del audio grabado hasta ahora, sin detener la grabación (para la vista previa en vivo).
    func snapshot() -> [Float] {
        lock.withLock { samples }
    }

    private func process(_ buffer: AVAudioPCMBuffer) {
        guard let converter, !lock.withLock({ paused }) else { return }
        let ratio = targetFormat.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
        guard let output = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else { return }

        var consumed = false
        var error: NSError?
        converter.convert(to: output, error: &error) { _, status in
            if consumed {
                status.pointee = .noDataNow
                return nil
            }
            consumed = true
            status.pointee = .haveData
            return buffer
        }
        guard error == nil, let channel = output.floatChannelData?[0] else { return }
        let chunk = Array(UnsafeBufferPointer(start: channel, count: Int(output.frameLength)))
        lock.withLock { samples.append(contentsOf: chunk) }

        let now = CFAbsoluteTimeGetCurrent()
        if now - lastLevelTime > 1.0 / 30.0, !chunk.isEmpty {
            lastLevelTime = now
            var sum: Float = 0
            for s in chunk { sum += s * s }
            let rms = sqrt(sum / Float(chunk.count))
            // Escala logarítmica: -50 dB → 0, -10 dB → 1.
            let db = 20 * log10(max(rms, 1e-6))
            let level = max(0, min(1, (db + 50) / 40))
            DispatchQueue.main.async { [weak self] in self?.onLevel?(level) }
        }
    }
}

enum RecorderError: LocalizedError {
    case noInputDevice

    var errorDescription: String? {
        switch self {
        case .noInputDevice: return "No se ha encontrado ningún micrófono."
        }
    }
}
