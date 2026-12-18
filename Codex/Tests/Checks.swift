import AVFoundation
import AppKit
import Carbon.HIToolbox
import Combine
import CoreAudio
import Foundation

@main
struct Checks {
    @MainActor static func main() async throws {
        let suiteName = "es.sermo.tests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suiteName)!
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suiteName)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            defaults.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: folder)
        }
        checkLanguages()
        checkTriggers()
        checkRightOption()
        await checkLoginItem()
        checkAudio()
        try await checkEngines(defaults)
        checkText(defaults)
        checkHistory(defaults, folder)
        try await checkProcess(folder)
        print("Pruebas de Sermo superadas.")
    }

    private static func checkLanguages() {
        let suite = "es.sermo.languages." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        // Una instalación anterior usaba detección automática y un borrador en español.
        defaults.set(true, forKey: "introduced")
        defaults.set("ca", forKey: PrefKey.language)
        defaults.set(true, forKey: PrefKey.rightOption)
        Preferences.register(defaults)
        precondition(AppLanguage.load(from: defaults) == .english)
        precondition(Preferences(defaults).language == "ca")
        precondition(EngineChoice.load(from: defaults).localLanguage == nil)
        precondition(Preferences(defaults).previewLanguage == "es_ES")
        precondition(defaults.bool(forKey: PrefKey.rightOption))

        defaults.removePersistentDomain(forName: suite)
        Preferences.register(defaults)
        precondition(Preferences(defaults).language == "en")
        precondition(Preferences(defaults).previewLanguage == "en_US")
        precondition(EngineChoice.load(from: defaults).localLanguage == "en")
        defaults.set(true, forKey: "introduced")
        defaults.set(AppLanguage.spanish.rawValue, forKey: AppLanguage.preference)
        Preferences.register(defaults)
        precondition(AppLanguage.load(from: defaults) == .spanish)
        precondition(Preferences(defaults).language == "en")
        precondition(Preferences(defaults).previewLanguage == "en_US")
        precondition(EngineChoice.load(from: defaults).language == "en")

        let model = "Parakeet V3"
        precondition(AppLanguage.english.text("Download \(model)") == "Download Parakeet V3")
        precondition(AppLanguage.spanish.text("Download \(model)") == "Descargar Parakeet V3")
        precondition(AppLanguage.spanish.languageName("auto") == "Detección automática")
        precondition(AppLanguage.english.languageName("auto") == "Auto-detect")
        precondition(AppLanguage.english.languageName("es") == "Spanish")
        precondition(AppLanguage.spanish.languageName("en") == "Inglés")
        print("✓ Idioma inicial, actualización, atajos e idiomas independientes")
    }

    @MainActor private static func checkLoginItem() async {
        // Simular una respuesta lenta de macOS sin registrar el ejecutable de pruebas.
        typealias Reply = CheckedContinuation<LoginItemSettings.Result, Never>
        let (requests, queue) = AsyncStream<(Bool?, Reply)>.makeStream()
        let login = LoginItemSettings { value in
            await withCheckedContinuation { queue.yield((value, $0)) }
        }
        var iterator = requests.makeAsyncIterator()
        login.refresh()
        login.refresh()
        let (read, initial) = await iterator.next()!
        precondition(read == nil && login.enabled == nil)
        initial.resume(returning: .init(enabled: true, needsApproval: false, error: nil))
        for await enabled in login.$enabled.values where enabled == true { break }

        login.refresh()
        let (_, stale) = await iterator.next()!
        login.setEnabled(false)
        precondition(login.saving && login.enabled == false)
        stale.resume(returning: .init(enabled: true, needsApproval: false, error: nil))
        let (request, changed) = await iterator.next()!
        precondition(request == false && login.enabled == false)
        changed.resume(returning: .init(enabled: false, needsApproval: false, error: nil))
        for await saving in login.$saving.values where !saving { break }
        precondition(login.enabled == false && login.error == nil)

        login.setEnabled(true)
        let (_, failure) = await iterator.next()!
        failure.resume(returning: .init(enabled: false, needsApproval: false, error: "Prueba"))
        for await saving in login.$saving.values where !saving { break }
        precondition(login.enabled == false && login.error == "Prueba")
        queue.finish()
        print("✓ Inicio de sesión sin bloqueo, consultas duplicadas ni respuestas obsoletas")
    }

    private static func checkTriggers() {
        var t = Trigger()
        precondition(t.press(at: 0, mode: .automatic, recording: false) == .start)
        precondition(t.press(at: 0.1, mode: .automatic, recording: true) == .none)
        precondition(t.release(at: 0.2) == .none)
        precondition(t.press(at: 1, mode: .automatic, recording: true) == .finish)
        precondition(t.release(at: 2) == .none)
        precondition(t.press(at: 3, mode: .automatic, recording: false) == .start)
        precondition(t.release(at: 4) == .finish)
        precondition(t.press(at: 5, mode: .hold, recording: false) == .start)
        precondition(t.release(at: 5.2) == .finish)
        precondition(t.press(at: 6, mode: .toggle, recording: false) == .start)
        precondition(t.release(at: 8) == .none)
        precondition(t.press(at: 9, mode: .doubleTap, recording: false) == .none)
        precondition(t.release(at: 9.1) == .none)
        precondition(t.press(at: 10, mode: .doubleTap, recording: false) == .none)
        precondition(t.release(at: 10.1) == .none)
        precondition(t.press(at: 10.2, mode: .doubleTap, recording: false) == .start)
        precondition(t.release(at: 11) == .none)
        print("✓ Atajos, repeticiones y modos de activación")
    }

    private static func checkRightOption() {
        var option = RightOption()
        let right = UInt16(kVK_RightOption)
        let left = UInt16(kVK_Option)
        let rightFlags = NSEvent.ModifierFlags.option.union(.init(rawValue: 0x40))
        let leftFlags = NSEvent.ModifierFlags.option.union(.init(rawValue: 0x20))
        precondition(option.flagsChanged(code: left, flags: leftFlags) != .press)
        precondition(!option.down)
        precondition(option.flagsChanged(code: right, flags: rightFlags) == .press)
        precondition(option.flagsChanged(code: right, flags: rightFlags) == nil)
        precondition(option.flagsChanged(code: right, flags: []) == .release)
        precondition(option.flagsChanged(code: right, flags: [.option]) == .press)
        precondition(option.flagsChanged(code: right, flags: leftFlags) == .release)
        precondition(option.flagsChanged(code: right, flags: [.option, .shift]) == .chord)
        precondition(option.flagsChanged(code: right, flags: [.shift]) == .release)
        precondition(option.flagsChanged(code: right, flags: leftFlags.union(rightFlags)) == .chord)
        precondition(option.flagsChanged(code: right, flags: leftFlags) == .release)

        var t = Trigger()
        func press(_ time: Double, recording: Bool = false) -> Trigger.Action {
            t.press(at: time, mode: .holdAndDoubleTap, recording: recording, standalone: true)
        }
        // Un toque no graba, incluso si un temporizador llega tarde.
        precondition(press(0) == .waitForHold)
        precondition(t.release(at: 0.06) == .none)
        precondition(t.holdElapsed() == .none)
        precondition(press(1) == .waitForHold)
        precondition(t.holdElapsed() == .start)
        precondition(t.holdElapsed() == .none)
        precondition(t.release(at: 3) == .finish)
        precondition(t.release(at: 3.1) == .none)

        // Dos toques inician. Al soltar el segundo sigue grabando.
        precondition(press(4) == .waitForHold)
        precondition(t.release(at: 4.1) == .none)
        precondition(press(4.23) == .start)
        precondition(t.release(at: 4.29) == .none)
        precondition(press(5, recording: true) == .none)
        precondition(t.chord() == .none) // ⌥ + flecha en manos libres
        precondition(t.release(at: 5.2) == .none)
        precondition(press(6, recording: true) == .none)
        precondition(t.release(at: 6.1) == .finish)

        // Opción como modificador o Esc invalidan el gesto.
        precondition(press(7) == .waitForHold)
        precondition(t.chord() == .none)
        precondition(t.holdElapsed() == .none)
        precondition(t.release(at: 7.1) == .none)
        precondition(press(7.23) == .waitForHold)
        precondition(t.holdElapsed() == .start)
        precondition(t.chord() == .cancel)
        precondition(t.release(at: 8) == .none)
        precondition(press(9) == .waitForHold)
        t = Trigger()
        precondition(t.holdElapsed() == .none && t.release(at: 10) == .none)

        // ⌥⌘V con Opción derecha en ambos órdenes. El siguiente toque sigue siendo el primero.
        let both = rightFlags.union(.command)
        precondition(option.flagsChanged(code: right, flags: both) == .chord)
        precondition(t.chord() == .none)
        precondition(option.flagsChanged(code: right, flags: [.command]) == .release)
        precondition(t.release(at: 11) == .none)
        precondition(option.flagsChanged(code: right, flags: rightFlags) == .press)
        precondition(press(11.1) == .waitForHold)
        precondition(option.flagsChanged(code: UInt16(kVK_Command), flags: both) == .chord)
        precondition(t.chord() == .none)
        precondition(t.holdElapsed() == .none)
        precondition(option.flagsChanged(code: right, flags: [.command]) == .release)
        precondition(t.release(at: 11.2) == .none)
        precondition(press(11.3) == .waitForHold)
        print("✓ Opción derecha, mantener, doble toque, combinaciones y cancelación")
    }

    private static func checkAudio() {
        let bt = Microphone(id: "bt", name: "bt", device: 1, transport: kAudioDeviceTransportTypeBluetooth)
        let mac = Microphone(id: "mac", name: "mac", device: 2, transport: kAudioDeviceTransportTypeBuiltIn)
        let devices = [bt, mac]
        precondition(Microphone.select(uid: "", avoidBluetooth: true, devices: devices, defaultDevice: 1)?.id == "mac")
        precondition(Microphone.select(uid: "", avoidBluetooth: false, devices: devices, defaultDevice: 1)?.id == "bt")
        precondition(Microphone.select(uid: "bt", avoidBluetooth: true, devices: devices, defaultDevice: 2)?.id == "bt")
        precondition(Microphone.select(uid: "missing", avoidBluetooth: true, devices: devices, defaultDevice: 2) == nil)

        for rate in [16_000, 44_100, 48_000] {
            let format = AVAudioFormat(standardFormatWithSampleRate: Double(rate), channels: 2)!
            let converter = AVAudioConverter(from: format, to: LocalPreview.format)!
            let block = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(rate))!
            block.frameLength = block.frameCapacity
            for i in 0..<rate {
                let signal = 0.3 * sin(440 * 2 * Float.pi * Float(i) / Float(rate))
                block.floatChannelData![0][i] = signal
                block.floatChannelData![1][i] = signal
            }
            let converted = Recorder.convert(block, with: converter)!
            precondition(abs(Int(converted.frameLength) - PCM.rate) < 100)
            precondition(UnsafeBufferPointer(start: converted.int16ChannelData![0], count: 400)[300..<400].contains { abs($0) > 4000 })
        }
        let bytes = PCM.wav([0, 1, -1, 32767, -32768])
        precondition(bytes.count == 54 && bytes[4] == 46 && bytes[40] == 10)
        precondition(String(decoding: bytes.prefix(4), as: UTF8.self) == "RIFF")
        precondition(Array(bytes.suffix(10)) == [0,0,1,0,255,255,255,127,0,128])
        print("✓ Selección de micrófono, conversión de audio y contenedor WAV")
    }

    private static func checkEngines(_ settings: UserDefaults) async throws {
        precondition(EngineChoice.load(from: settings) == EngineChoice())
        let samples = [Int16](repeating: 500, count: PCM.rate)
        var choice = EngineChoice(source: .local, language: "es", corrector: LLMPreset.defaultModelId)
        settings.set("ca", forKey: PrefKey.language)
        for model in SpeechModelOption.allCases {
            choice.model = model
            choice.save(to: settings)
            let loaded = EngineChoice.load(from: settings)
            precondition(loaded == choice && loaded.localLanguage == (model == .parakeetV2 ? nil : "es"))
            precondition(Preferences(settings).language == "ca")
            let text = try await loaded.transcribe(samples, cloud: { preconditionFailure("Invocación remota inesperada") },
                                                    local: { " Correcto. " })
            precondition(text == "Correcto.")
            do {
                _ = try await loaded.transcribe(samples, cloud: { preconditionFailure("Reenvío remoto inesperado") },
                                                local: { throw TranscriptionError.invalid })
                preconditionFailure("El fallo local debe propagarse")
            } catch TranscriptionError.invalid {}
        }
        precondition(choice.allowsRetry(from: .chatGPT) && choice.allowsRetry(from: .local))
        choice.source = .chatGPT
        choice.save(to: settings)
        precondition(EngineChoice.load(from: settings) == choice)
        precondition(!choice.allowsRetry(from: .local) && choice.allowsRetry(from: .chatGPT))
        let cloud = try await choice.transcribe(samples, cloud: { "ChatGPT" },
                                                 local: { preconditionFailure("Se ha cargado un modelo sin necesidad") })
        precondition(cloud == "ChatGPT")
        settings.set("desconocido", forKey: "transcriptionSource")
        precondition(EngineChoice.load(from: settings).source == .local)
        print("✓ ChatGPT y cuatro modelos locales, preferencias por motor y protección de reintentos")
    }

    private static func checkText(_ settings: UserDefaults) {
        PersonalDictionary.save([DictionaryTerm(term: "Sermo", variants: ["ser mo"])], to: settings)
        settings.set(true, forKey: PrefKey.trimPeriod)
        settings.set(true, forKey: PrefKey.appendSpace)
        let prefs = Preferences(settings)
        precondition(prefs.format("Probar SER   MO.") == "Probar Sermo ")
        precondition(prefs.format("ser moderno...") == "ser moderno... ")
        precondition(prefs.format("¿Todo bien?") == "¿Todo bien? ")
        print("✓ Diccionario y formato")
    }

    @MainActor private static func checkHistory(_ settings: UserDefaults, _ folder: URL) {
        let file = folder.appendingPathComponent("history.json")
        let history = History(settings: settings, file: file)
        let item = Transcript(text: "texto de prueba", seconds: 2)
        history.add(item)
        precondition(history.items.isEmpty && !FileManager.default.fileExists(atPath: file.path))
        settings.set(1, forKey: PrefKey.historyDays)
        history.add(item)
        precondition(History(settings: settings, file: file).items == [item])
        history.prune(now: Date().addingTimeInterval(86500))
        precondition(history.items.isEmpty && !FileManager.default.fileExists(atPath: file.path))
        history.add(item)
        settings.set(0, forKey: PrefKey.historyDays)
        history.prune()
        precondition(!FileManager.default.fileExists(atPath: file.path))
        print("✓ Historial opcional, caducidad y eliminación")
    }

    private static func checkProcess(_ folder: URL) async throws {
        let helper = folder.appendingPathComponent("asr")
        let auth = folder.appendingPathComponent("auth.json")
        let engine = CodexASR(executable: helper, authFile: auth)
        precondition(engine.setupError == .missingTool)
        func script(_ source: String) throws {
            try ("#!/bin/sh\n" + source + "\n").write(to: helper, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: helper.path)
        }
        try script(#"""
        test "$2" = "/dev/stdin" || exit 1
        test "$(/usr/bin/wc -c < /dev/stdin)" -eq 320044 || exit 2
        echo '{"text":"  Hola, mañana.  "}'
        """#)
        precondition(engine.setupError == .session)
        try Data("{}".utf8).write(to: auth)
        precondition(!engine.arguments(language: "auto").contains("--language"))
        precondition(engine.arguments(language: "en").suffix(2) == ["--language", "en"])
        precondition(engine.arguments(language: "es").suffix(2) == ["--language", "es"])
        let samples = [Int16](repeating: 500, count: 160000)
        let result = try await engine.transcribe(samples, language: "es")
        precondition(result == "Hola, mañana.")
        for (command, expected): (String, TranscriptionError) in [
            ("echo 'HTTP 401' >&2; exit 1", .session),
            ("echo 'HTTP 429' >&2; exit 1", .limit),
            ("echo 'connection failed' >&2; exit 1", .network),
            ("/bin/cat >/dev/null; echo 'not JSON'", .invalid),
            ("/bin/cat >/dev/null; echo '{\"text\":\"\"}'", .silent)
        ] {
            try script(command)
            do {
                _ = try await engine.transcribe(samples, language: "auto")
                preconditionFailure("Se esperaba un error")
            } catch let error as TranscriptionError { precondition(error == expected) }
        }
        try script("exec /bin/sleep 8")
        let start = Date()
        let task = Task { try await engine.transcribe(samples, language: "auto") }
        try await Task.sleep(for: .milliseconds(130))
        task.cancel()
        do {
            _ = try await task.value
            preconditionFailure("Se esperaba una cancelación")
        } catch is CancellationError {}
        precondition(Date().timeIntervalSince(start) < 3)
        print("✓ Comunicación por memoria, idiomas, errores de red, sesión y cancelación")
    }
}
