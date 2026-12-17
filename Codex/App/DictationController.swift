import AppKit
import AVFoundation
import Speech
import KeyboardShortcuts

@MainActor
final class DictationController: ObservableObject {
    static let shared = DictationController()
    private let state = AppState.shared
    private let keys = HotkeyManager()
    private let overlay = OverlayController()
    private let transcription = TranscriptionService.shared
    private var selected = EngineChoice()
    private(set) var retainedSource: TranscriptionSource?
    private let option = RightOptionMonitor()
    private var trigger = Trigger()
    private var hold: Task<Void, Never>?
    private var usingRightOption = false
    private var recorder: Recorder?
    private var previewGeneration = 0
    private var preview: Task<Void, Never>?
    private var upload: Task<Void, Never>?
    private var dismissal: Task<Void, Never>?
    private var expiry: Task<Void, Never>?
    private var demonstration: Task<Void, Never>?
    private var startWatchdog: Task<Void, Never>?
    private var preferences = Preferences()
    private var target: PasteTarget?
    private var retained: [Int16]?
    @Published private(set) var canRetry = false
    @Published private(set) var lastText: String?
    @Published private(set) var lastError: String?
    @Published private(set) var isDemonstrating = false
    @Published private(set) var dictateShortcut: String?
    @Published private(set) var pasteShortcut: String?
    @Published var appearance = OverlayAppearance.load() {
        didSet {
            guard oldValue != appearance else { return }
            appearance.save()
            overlay.apply(appearance)
            if oldValue.previewsAudio != appearance.previewsAudio, let recorder {
                configurePreview(for: recorder)
            }
            if isDemonstrating && !appearance.isVisible(in: .recording) { cancel() }
        }
    }

    func start() {
        transcription.prepare()
        overlay.apply(appearance)
        keys.onPress = { [weak self] in self?.press(at: ProcessInfo.processInfo.systemUptime, right: false) }
        keys.onRelease = { [weak self] in self?.release(at: ProcessInfo.processInfo.systemUptime, right: false) }
        keys.onCancel = { [weak self] in self?.cancel() }
        keys.onFnChord = { [weak self] in self?.chord(right: false) }
        option.onInput = { [weak self] input, timestamp in
            guard let self else { return }
            switch input {
            case .press: self.press(at: timestamp, right: true)
            case .release: self.release(at: timestamp, right: true)
            case .chord: self.chord(right: true)
            case .escape: self.cancel()
            }
        }
        keys.onPasteLast = { [weak self] in self?.pasteLast() }
        overlay.model.canCancelUpload = true
        overlay.actions = OverlayActions(togglePause: { [weak self] in self?.togglePause() },
                                         cancel: { [weak self] in self?.cancel() },
                                         finish: { [weak self] in self?.finish() })
        applyShortcuts()
        refreshShortcutLabels()
    }

    func refreshShortcutLabels() {
        dictateShortcut = KeyboardShortcuts.Name.dictate.shortcut?.description
        pasteShortcut = KeyboardShortcuts.Name.pasteLast.shortcut?.description
    }

    var rightOptionEnabled: Bool { option.isEnabled }

    private(set) var shortcutAccess = false

    func applyShortcuts(trusted: Bool = Permissions.isAccessibilityTrusted) {
        let d = UserDefaults.standard
        shortcutAccess = trusted
        let right = d.bool(forKey: PrefKey.rightOption)
        resetGesture()
        if right { KeyboardShortcuts.disable(.dictate) }
        else { KeyboardShortcuts.enable(.dictate) }
        option.setEnabled(right && trusted)
        keys.setFnKeyEnabled(d.bool(forKey: PrefKey.useFn) && trusted)
    }

    private func resetGesture() {
        hold?.cancel()
        hold = nil
        trigger = Trigger()
    }

    private func press(at timestamp: TimeInterval, right: Bool) {
        guard !state.phase.isBusy || state.phase == .recording else { return }
        // Al grabar una combinación, Opción derecha y Fn forman parte del nuevo atajo.
        if NSApp.isActive, let responder = NSApp.keyWindow?.firstResponder,
           sequence(first: responder, next: { $0.nextResponder }).contains(where: { $0 is KeyboardShortcuts.RecorderCocoa }) {
            return
        }
        if usingRightOption != right {
            resetGesture()
            usingRightOption = right
        }
        let mode = TriggerMode(rawValue: UserDefaults.standard.string(forKey: PrefKey.mode) ?? "") ?? .automatic
        let action = trigger.press(at: timestamp, mode: mode, recording: state.phase == .recording, standalone: right)
        perform(action)
    }

    private func release(at timestamp: TimeInterval, right: Bool) {
        guard right == usingRightOption else { return }
        hold?.cancel()
        hold = nil
        perform(trigger.release(at: timestamp))
    }

    private func chord(right: Bool) {
        guard right == usingRightOption else { return }
        hold?.cancel()
        hold = nil
        perform(trigger.chord())
    }

    private func perform(_ action: Trigger.Action) {
        switch action {
        case .start: begin()
        case .finish: finish()
        case .cancel: cancel()
        case .waitForHold:
            hold = Task { [weak self] in
                try? await Task.sleep(for: .seconds(Trigger.holdDelay))
                guard !Task.isCancelled, let self, !self.state.phase.isBusy else { return }
                self.perform(self.trigger.holdElapsed())
            }
        case .none: break
        }
    }

    func toggleFromMenu() {
        if state.phase == .recording { finish() }
        else if !state.phase.isBusy {
            resetGesture()
            begin()
        }
    }

    private func begin() {
        dismissal?.cancel()
        state.liveText = ""
        lastError = nil
        selected = transcription.choice
        if let error = transcription.setupError { fail(error); return }
        switch Permissions.microphoneStatus {
        case .authorized: break
        case .notDetermined:
            Task {
                let allowed = await Permissions.requestMicrophone()
                guard !state.phase.isBusy else { return }
                if !allowed { fail("Activa el micrófono en Ajustes del Sistema.") }
                else { AppDelegate.shared?.showSettings() }
            }
            return
        default:
            fail("Activa el micrófono en Ajustes del Sistema.")
            Permissions.openMicrophoneSettings()
            return
        }

        preferences = Preferences()
        target = PasteTarget()
        let capture = Recorder()
        recorder = capture
        state.resetLevels()
        state.isPaused = false
        overlay.model.elapsed = 0

        configurePreview(for: capture)
        do {
            try capture.start(preferences: preferences) { [weak self, weak capture] event in
                guard let self, let capture, self.recorder === capture else { return }
                switch event {
                case .level(let value, let total):
                    self.startWatchdog?.cancel()
                    self.startWatchdog = nil
                    guard !self.state.isPaused else { return }
                    self.state.pushLevel(value)
                    let elapsed = total / PCM.rate
                    if self.overlay.model.elapsed != elapsed { self.overlay.model.elapsed = elapsed }
                case .limit: self.finish()
                case .interrupted: self.interruptRecording()
                }
            }
        } catch {
            _ = stopCapture()
            fail(error)
            return
        }
        discardRetry()
        sound("Tink")
        state.phase = .recording
        keys.setCancelEnabled(true)
        overlay.show()
        startWatchdog = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, let self, !self.state.isPaused else { return }
            self.interruptRecording()
        }
    }

    /// Conecta o desconecta solo el borrador local. El audio del dictado sigue acumulándose.
    private func configurePreview(for capture: Recorder) {
        previewGeneration += 1
        preview?.cancel()
        preview = nil
        state.liveText = ""
        guard appearance.previewsAudio else {
            capture.setPreview(nil)
            return
        }
        let generation = previewGeneration
        let locale = preferences.previewLanguage
        let (stream, continuation) = AsyncStream<AnalyzerInput>.makeStream(bufferingPolicy: .bufferingNewest(160))
        capture.setPreview(continuation)
        preview = Task { [weak self, weak capture] in
            try? await LocalPreview.run(localeID: locale, stream: stream) { [weak self, weak capture] text in
                guard let self, let capture, self.recorder === capture, self.previewGeneration == generation,
                      !self.state.isPaused else { return }
                self.state.liveText = text
            }
        }
    }

    /// Prueba con datos sintéticos. No inicia una captura ni envía audio.
    func showDemo() {
        if demonstration != nil { cancel(); return }
        guard !state.phase.isBusy, appearance.isVisible(in: .recording) else { return }
        isDemonstrating = true
        resetGesture()
        dismissal?.cancel()
        keys.setCancelEnabled(true)
        state.phase = .recording
        state.isPaused = false
        state.liveText = "Vista previa · El micrófono está apagado."
        state.levels = OverlaySnapshot.sampleLevels(at: 0)
        overlay.model.elapsed = 0
        overlay.show()
        demonstration = Task {
            var tick = 0
            for _ in 0..<240 {
                try? await Task.sleep(for: .milliseconds(50))
                guard !Task.isCancelled else { return }
                if !state.isPaused {
                    tick += 1
                    state.levels = OverlaySnapshot.sampleLevels(at: Double(tick) / 20)
                    if tick.isMultiple(of: 20) { overlay.model.elapsed = tick / 20 }
                }
            }
            cancel()
        }
    }

    func togglePause() {
        guard recorder != nil || demonstration != nil else { return }
        state.isPaused.toggle()
        recorder?.pause(state.isPaused)
        if state.isPaused { state.resetLevels() }
        if demonstration != nil {
            state.liveText = state.isPaused ? "Vista previa · En pausa." : "Vista previa · El micrófono está apagado."
        }
    }

    private func stopCapture() -> [Int16] {
        demonstration?.cancel()
        demonstration = nil
        isDemonstrating = false
        let captured = recorder?.stop() ?? []
        recorder = nil
        preview?.cancel()
        preview = nil
        startWatchdog?.cancel()
        startWatchdog = nil
        overlay.model.elapsed = nil
        state.isPaused = false
        return captured
    }

    func interruptRecording() {
        option.reset()
        resetGesture()
        guard state.phase == .recording else { return }
        if demonstration != nil { cancel(); return }
        let samples = stopCapture()
        if samples.count >= PCM.minimum { retainForRetry(samples) }
        fail("Grabación interrumpida. Revisa el micrófono." + (canRetry ? " Puedes recuperar el audio desde el menú." : ""))
    }

    func finish() {
        guard state.phase == .recording else { return }
        if demonstration != nil { cancel(); return }
        let samples = stopCapture()
        guard samples.count >= PCM.minimum else { cancel(); return }
        sound("Pop")
        process(samples)
    }

    func retry() {
        guard !state.phase.isBusy, let samples = retained, let retainedSource else { return }
        let next = transcription.choice
        guard next.allowsRetry(from: retainedSource) else {
            fail("Este audio se grabó en modo local. Elige «En este Mac» para reintentarlo.")
            return
        }
        if let error = transcription.setupError { fail(error); return }
        selected = next
        dismissal?.cancel()
        discardRetry()
        state.liveText = ""
        preferences = Preferences()
        target = PasteTarget()
        process(samples)
    }

    private func process(_ samples: [Int16]) {
        lastError = nil
        keys.setCancelEnabled(true)
        state.phase = .transcribing
        overlay.show()
        let prefs = preferences
        let engine = selected
        upload = Task {
            do {
                let result = try await transcription.transcribe(samples, with: engine, prefs: prefs) { [weak self] in
                    self?.state.phase = .correcting
                }
                try Task.checkCancellation()
                lastText = result
                History.shared.add(Transcript(text: result, seconds: Double(samples.count) / Double(PCM.rate)))
                let mode: OutputMode = prefs.output == .paste && target?.isCurrent == true ? .paste : .clipboard
                let output = TextInserter.insert(result, mode: mode, restoreClipboard: prefs.restore)
                flash(.done(pasted: output == .pasted), message: appearance.showsResult ? result : "")
            } catch {
                guard !Task.isCancelled else { return }
                if error as? TranscriptionError != .silent { retainForRetry(samples) }
                fail(error)
            }
        }
    }

    private func retainForRetry(_ samples: [Int16]) {
        expiry?.cancel()
        retained = samples
        retainedSource = selected.source
        canRetry = true
        expiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(300))
            guard !Task.isCancelled else { return }
            self?.discardRetry()
        }
    }

    func discardRetry() {
        expiry?.cancel()
        retained = nil
        retainedSource = nil
        canRetry = false
    }

    func pasteLast(copyOnly: Bool = false) {
        guard !state.phase.isBusy else { return }
        guard let lastText else {
            flash(.failed("Todavía no hay ningún dictado para pegar."))
            return
        }
        let mode: OutputMode = copyOnly || !PasteTarget().isCurrent ? .clipboard : .paste
        let result = TextInserter.insert(lastText, mode: mode, restoreClipboard: Preferences().restore)
        flash(.done(pasted: result == .pasted))
    }

    func forgetLast() { lastText = nil }

    func cancel() {
        resetGesture()
        guard state.phase.isBusy else { return }
        upload?.cancel()
        upload = nil
        _ = stopCapture()
        target = nil
        keys.setCancelEnabled(false)
        state.phase = .idle
        state.liveText = ""
        overlay.hide()
    }

    private func fail(_ error: Error) { fail(error.localizedDescription) }

    private func fail(_ message: String) {
        lastError = message
        flash(.failed(message))
    }

    private func flash(_ phase: DictationPhase, message: String = "") {
        dismissal?.cancel()
        keys.setCancelEnabled(false)
        target = nil
        upload = nil
        resetGesture()
        state.liveText = message
        state.phase = phase
        overlay.show()
        let delay: Duration = if case .failed = phase { .seconds(4) } else { .milliseconds(1500) }
        dismissal = Task {
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            state.phase = .idle
            state.liveText = ""
            overlay.hide()
        }
    }

    private func sound(_ name: NSSound.Name) {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: PrefKey.sound), let sound = NSSound(named: name) else { return }
        sound.volume = defaults.float(forKey: PrefKey.volume)
        sound.play()
    }
}
