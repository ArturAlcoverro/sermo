import Foundation

/// Audio → texto → texto corregido. Compartido por el dictado normal y el modo de prueba por línea de comandos.
struct DictationPipeline {
    struct Output {
        var rawText: String
        var finalText: String
        var transcriptionMs: Int
        var correctionMs: Int?
        var correctionFallback: Bool
    }

    let speech: SpeechToTextEngine
    let corrector: TextCorrector?
    let prefs: Preferences

    func transcribe(_ samples: [Float]) async throws -> String {
        let language = prefs.language == "auto" ? nil : prefs.language
        let text = try await speech.transcribe(samples, languageCode: language)
        return PersonalDictionary.applyReplacements(to: text, terms: prefs.dictionary)
    }

    static func correct(
        _ raw: String, with corrector: TextCorrector, prefs: Preferences
    ) async throws -> (text: String, fallback: Bool) {
        guard !raw.isEmpty else { return (raw, false) }
        let system = CorrectionPrompt.systemPrompt(base: prefs.correctionPrompt, dictionary: prefs.dictionary)
        let output = try await corrector.correct(raw, systemPrompt: system)
        if let clean = CorrectionPrompt.sanitize(output, original: raw) {
            return (clean, false)
        }
        NSLog("Sermo: corrección descartada, se usa la transcripción original. Salida del LLM: %@", output)
        return (raw, true)
    }

    func run(_ samples: [Float], onCorrecting: @MainActor () -> Void = {}) async throws -> Output {
        let t0 = Date()
        let raw = try await transcribe(samples)
        let sttMs = Int(Date().timeIntervalSince(t0) * 1000)
        guard let corrector, !raw.isEmpty else {
            return Output(rawText: raw, finalText: raw, transcriptionMs: sttMs, correctionMs: nil, correctionFallback: false)
        }
        await onCorrecting()
        let t1 = Date()
        let corrected: (text: String, fallback: Bool)
        do {
            corrected = try await Self.correct(raw, with: corrector, prefs: prefs)
        } catch {
            NSLog("Sermo: error en la corrección: %@", error.localizedDescription)
            corrected = (raw, true)
        }
        return Output(
            rawText: raw,
            finalText: corrected.text,
            transcriptionMs: sttMs,
            correctionMs: Int(Date().timeIntervalSince(t1) * 1000),
            correctionFallback: corrected.fallback
        )
    }
}
