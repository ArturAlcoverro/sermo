import AVFoundation
import CoreAudio
import Speech

struct Microphone: Identifiable {
    let id: String
    let name: String
    let device: AudioDeviceID
    let transport: UInt32

    var bluetooth: Bool {
        transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE
    }

    private static let system = AudioObjectID(kAudioObjectSystemObject)

    private static func address(_ selector: AudioObjectPropertySelector,
                                scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal)
        -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func number(_ device: AudioObjectID, _ key: AudioObjectPropertySelector) -> UInt32 {
        var property = address(key)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout.size(ofValue: value))
        guard AudioObjectGetPropertyData(device, &property, 0, nil, &size, &value) == noErr else { return 0 }
        return value
    }

    private static func string(_ device: AudioObjectID, _ key: AudioObjectPropertySelector) -> String? {
        var property = address(key)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout.size(ofValue: value))
        guard AudioObjectGetPropertyData(device, &property, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    static var available: [Self] {
        var property = address(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &property, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.stride)
        guard AudioObjectGetPropertyData(system, &property, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap { device in
            var inputs = address(kAudioDevicePropertyStreams, scope: kAudioDevicePropertyScopeInput)
            var bytes: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(device, &inputs, 0, nil, &bytes) == noErr, bytes > 0,
                  number(device, kAudioDevicePropertyDeviceIsAlive) != 0,
                  let id = string(device, kAudioDevicePropertyDeviceUID),
                  let name = string(device, kAudioObjectPropertyName) else { return nil }
            return Self(id: id, name: name, device: device,
                        transport: number(device, kAudioDevicePropertyTransportType))
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func select(uid: String, avoidBluetooth: Bool, devices: [Self] = available,
                       defaultDevice: AudioDeviceID = number(system, kAudioHardwarePropertyDefaultInputDevice)) -> Self? {
        if !uid.isEmpty { return devices.first { $0.id == uid } }
        let current = devices.first { $0.device == defaultDevice }
        if avoidBluetooth, current?.bluetooth == true {
            return devices.first { $0.transport == kAudioDeviceTransportTypeBuiltIn }
                ?? devices.first { !$0.bluetooth } ?? current
        }
        return current
    }
}

final class Recorder {
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var preview: AsyncStream<AnalyzerInput>.Continuation?
    private var samples = [Int16]()
    private var paused = false
    private var stopped = false
    private var installed = false
    private var changed: NSObjectProtocol?
    private var active = false

    enum Event {
        case level(Float, Int)
        case interrupted
        case limit
    }

    func setPreview(_ input: AsyncStream<AnalyzerInput>.Continuation?) {
        let previous = lock.withLock {
            defer { preview = input }
            return preview
        }
        previous?.finish()
    }

    func start(preferences: Preferences, onEvent: @escaping @MainActor (Event) -> Void) throws {
        guard let mic = Microphone.select(uid: preferences.deviceUID, avoidBluetooth: preferences.avoidBluetooth)
        else { throw DeviceError.missing }
        let input = engine.inputNode
        if input.auAudioUnit.deviceID != mic.device {
            try input.auAudioUnit.setDeviceID(mic.device)
        }
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0,
              let converter = AVAudioConverter(from: format, to: LocalPreview.format) else { throw DeviceError.missing }

        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self, !self.lock.withLock({ self.paused || self.stopped }) else { return }
            guard let output = Self.convert(buffer, with: converter), let ptr = output.int16ChannelData?[0] else {
                DispatchQueue.main.async { onEvent(.interrupted) }
                return
            }
            let count = Int(output.frameLength)
            guard count > 0 else { return }
            let data = UnsafeBufferPointer(start: ptr, count: count)
            let (total, preview) = self.lock.withLock { () -> (Int, AsyncStream<AnalyzerInput>.Continuation?) in
                guard !self.paused, !self.stopped else { return (0, nil) }
                self.samples.append(contentsOf: data.prefix(PCM.maximum - self.samples.count))
                if self.samples.count == PCM.maximum { self.stopped = true }
                return (self.samples.count, self.preview)
            }
            guard total > 0 else { return }
            preview?.yield(AnalyzerInput(buffer: output))
            let rms = sqrt(data.reduce(Float(0)) { $0 + Float($1) * Float($1) } / Float(count)) / 32768
            let level = max(0, min(1, (20 * log10(max(rms, 1e-6)) + 50) / 40))
            DispatchQueue.main.async { onEvent(total == PCM.maximum ? .limit : .level(level, total)) }
        }
        installed = true
        engine.prepare()
        do { try engine.start() } catch {
            _ = stop()
            throw error
        }
        active = true
        changed = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange,
                                                          object: engine, queue: .main) { [weak self] _ in
            guard let self, self.active, !self.engine.isRunning else { return }
            MainActor.assumeIsolated { onEvent(.interrupted) }
        }
    }

    static func convert(_ buffer: AVAudioPCMBuffer, with converter: AVAudioConverter) -> AVAudioPCMBuffer? {
        let target = converter.outputFormat
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * target.sampleRate / buffer.format.sampleRate) + 32
        guard let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return nil }
        var offset: AVAudioFrameCount = 0
        var error: NSError?
        // Core Audio puede pedir solo 4096 fotogramas por turno. Entregar el bloque
        // completo en ese caso deja parte del audio retenida al cerrar el micrófono.
        let status = converter.convert(to: output, error: &error) { requested, flag in
            let count = min(requested, buffer.frameLength - offset)
            guard count > 0 else {
                flag.pointee = .noDataNow
                return nil
            }
            flag.pointee = .haveData
            defer { offset += count }
            if count == buffer.frameLength { return buffer }
            guard let slice = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: count) else {
                flag.pointee = .noDataNow
                return nil
            }
            slice.frameLength = count
            let stride = Int(buffer.format.streamDescription.pointee.mBytesPerFrame)
            let source = UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList)
            let dest = UnsafeMutableAudioBufferListPointer(slice.mutableAudioBufferList)
            for i in source.indices {
                dest[i].mData?.copyMemory(from: source[i].mData!.advanced(by: Int(offset) * stride),
                                         byteCount: Int(count) * stride)
            }
            return slice
        }
        return status == .error || error != nil ? nil : output
    }

    func pause(_ value: Bool) { lock.withLock { paused = value } }

    func stop() -> [Int16] {
        lock.withLock { stopped = true }
        setPreview(nil)
        active = false
        if let changed { NotificationCenter.default.removeObserver(changed) }
        if installed { engine.inputNode.removeTap(onBus: 0) }
        installed = false
        engine.stop()
        return lock.withLock {
            defer { samples = [] }
            return samples
        }
    }

    enum DeviceError: LocalizedError {
        case missing
        var errorDescription: String? { localized("Microphone unavailable. Choose another in Sermo settings.") }
    }
}
