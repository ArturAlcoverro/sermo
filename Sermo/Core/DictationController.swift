import AppKit
import AVFoundation

/// Orquesta un dictado: atajo → grabación → transcripción → corrección → pegar.
///
/// Comportamiento del atajo (igual con el atajo configurable que con Fn):
/// - Mantener pulsado: graba mientras se mantiene y transcribe al soltar.
/// - Pulsación corta: modo manos libres; graba hasta que se vuelva a pulsar.
/// - Esc cancela el dictado en curso.
@MainActor
final class DictationController {
    static let shared = DictationController()

    private let state = AppState.shared
    private let models = ModelManager.shared
    private let recorder = AudioRecorder()
    private let hotkeys = HotkeyManager()
    private let overlay = OverlayController()

    private var pressStartedAt: Date?
    private var processingTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?
    private var hideWorkItem: DispatchWorkItem?

    /// Por debajo de este tiempo, soltar la tecla activa el modo manos libres.
    private let tapThreshold: TimeInterval = 0.35
    /// Grabaciones más cortas se descartan (pulsaciones accidentales).
    private let minimumAudioSeconds = 0.3
    /// Cada cuánto se vuelve a transcribir el audio acumulado para la vista previa en vivo.
    private let previewInterval: Duration = .milliseconds(600)
    /// Audio nuevo mínimo (0,3 s) para que merezca la pena repetir la transcripción.
    private let previewMinNewSamples = Int(AudioRecorder.sampleRate * 0.3)

    func start() {
        recorder.onLevel = { [weak self] level in self?.state.pushLevel(level) }
        hotkeys.onPress = { [weak self] in self?.handlePress() }
        hotkeys.onRelease = { [weak self] in self?.handleRelease() }
        overlay.actions = OverlayActions(
            togglePause: { [weak self] in self?.togglePause() },
            cancel: { [weak self] in self?.cancel() },
            finish: { [weak self] in self?.finish() }
        )
        hotkeys.onCancel = { [weak self] in self?.cancel() }
        hotkeys.onFnChord = { [weak self] in
            guard let self, self.state.phase == .recording, self.pressStartedAt != nil else { return }
            self.cancel()
        }
        applyPreferences()
    }

    func applyPreferences() {
        hotkeys.setFnKeyEnabled(Preferences.current.useFnKey)
    }

    // MARK: - Atajo

    private func handlePress() {
        switch state.phase {
        case .recording:
            stopAndProcess()
        case .transcribing, .correcting:
            break
        case .idle, .done, .failed:
            beginRecording()
            pressStartedAt = Date()
        }
    }

    private func handleRelease() {
        guard state.phase == .recording, let started = pressStartedAt else { return }
        pressStartedAt = nil
        if Date().timeIntervalSince(started) >= tapThreshold {
            stopAndProcess()
        }
        // Si fue una pulsación corta, seguimos grabando en modo manos libres.
    }

    /// Para el menú de la barra superior: alterna empezar/terminar.
    func toggleFromMenu() {
        if state.phase == .recording {
            stopAndProcess()
        } else if !state.phase.isBusy {
            pressStartedAt = nil
            beginRecording()
        }
    }

    // MARK: - Botones del overlay

    private func togglePause() {
        guard state.phase == .recording else { return }
        state.isPaused.toggle()
        recorder.setPaused(state.isPaused)
        if state.isPaused { state.resetLevels() }
    }

    private func finish() {
        guard state.phase == .recording else { return }
        stopAndProcess()
    }

    // MARK: - Flujo

    private func beginRecording() {
        hideWorkItem?.cancel()
        state.liveText = ""
        state.isPaused = false
        guard models.speech != nil else {
            let message: String = switch state.speechStatus {
            case .failed(let error): "Error en el modelo de voz: \(error)"
            default: "El modelo de voz aún se está cargando…"
            }
            flash(.failed(message))
            return
        }
        switch Permissions.microphoneStatus {
        case .authorized:
            break
        case .notDetermined:
            Task {
                _ = await Permissions.requestMicrophone()
            }
            return
        default:
            flash(.failed("Sin acceso al micrófono. Actívalo en Ajustes del Sistema."))
            Permissions.openMicrophoneSettings()
            return
        }

        do {
            state.resetLevels()
            try recorder.start()
        } catch {
            flash(.failed("No se pudo grabar: \(error.localizedDescription)"))
            return
        }
        if Preferences.current.playSounds { NSSound(named: "Tink")?.play() }
        state.phase = .recording
        hotkeys.setCancelEnabled(true)
        overlay.show()
        startLivePreview()
    }

    /// Mientras se graba, transcribe una y otra vez todo el audio acumulado y lo muestra en el overlay.
    /// Parakeet procesa un minuto de audio en menos de un segundo, así que repetirlo entero es asumible.
    /// Cada pasada espera a que termine la anterior, de modo que en grabaciones largas el ritmo baja solo.
    private func startLivePreview() {
        previewTask?.cancel()
        guard let speech = models.speech else { return }
        let pipeline = DictationPipeline(speech: speech, corrector: nil, prefs: Preferences.current)
        previewTask = Task {
            var transcribedCount = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: previewInterval)
                guard !Task.isCancelled, state.phase == .recording else { return }
                let samples = recorder.snapshot()
                guard samples.count - transcribedCount >= previewMinNewSamples else { continue }
                transcribedCount = samples.count
                guard let text = try? await pipeline.transcribe(samples) else { continue }
                guard !Task.isCancelled, state.phase == .recording else { return }
                state.liveText = text
            }
        }
    }

    private func stopAndProcess() {
        previewTask?.cancel()
        state.isPaused = false
        let samples = recorder.stop()
        hotkeys.setCancelEnabled(false)
        pressStartedAt = nil
        let seconds = Double(samples.count) / AudioRecorder.sampleRate
        guard seconds >= minimumAudioSeconds else {
            state.phase = .idle
            overlay.hide()
            return
        }
        if Preferences.current.playSounds { NSSound(named: "Pop")?.play() }

        guard let speech = models.speech else { return }
        let prefs = Preferences.current
        let pipeline = DictationPipeline(speech: speech, corrector: models.corrector, prefs: prefs)
        state.phase = .transcribing

        processingTask = Task {
            do {
                let output = try await pipeline.run(samples) {
                    self.state.phase = .correcting
                }
                guard !Task.isCancelled else { return }
                guard !output.finalText.isEmpty else {
                    flash(.failed("No se ha detectado voz."))
                    return
                }
                state.liveText = output.finalText
                let result = TextInserter.insert(
                    output.finalText, mode: prefs.outputMode, restoreClipboard: prefs.restoreClipboard)
                HistoryStore.shared.add(HistoryItem(
                    date: Date(),
                    rawText: output.rawText,
                    finalText: output.finalText,
                    audioSeconds: seconds,
                    transcriptionMs: output.transcriptionMs,
                    correctionMs: output.correctionMs
                ))
                flash(.done(pasted: result == .pasted))
            } catch {
                guard !Task.isCancelled else { return }
                flash(.failed(error.localizedDescription))
            }
        }
    }

    func cancel() {
        guard state.phase.isBusy else { return }
        _ = recorder.stop()
        state.isPaused = false
        previewTask?.cancel()
        processingTask?.cancel()
        hotkeys.setCancelEnabled(false)
        pressStartedAt = nil
        state.phase = .idle
        overlay.hide()
    }

    /// Muestra un estado final en el overlay unos instantes y lo oculta.
    private func flash(_ phase: DictationPhase) {
        state.phase = phase
        overlay.show()
        hideWorkItem?.cancel()
        let delay: TimeInterval = if case .failed = phase { 2.5 } else { 0.9 }
        let item = DispatchWorkItem { [weak self] in
            guard let self, self.state.phase == phase else { return }
            self.state.phase = .idle
            self.overlay.hide()
        }
        hideWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }
}
