import SwiftUI

/// El mismo anclaje se usa para la ventana, su contenido y la vista previa.
enum OverlayPosition: String, CaseIterable, Identifiable {
    case notch, topLeft, top, topRight, bottomLeft, bottom, bottomRight
    var id: String { rawValue }

    var title: String {
        switch self {
        case .notch: localized("At the notch")
        case .topLeft: localized("Top left")
        case .top: localized("Top center")
        case .topRight: localized("Top right")
        case .bottomLeft: localized("Bottom left")
        case .bottom: localized("Bottom center")
        case .bottomRight: localized("Bottom right")
        }
    }

    var anchor: UnitPoint {
        switch self {
        case .notch, .top: .top
        case .topLeft: .topLeading
        case .topRight: .topTrailing
        case .bottomLeft: .bottomLeading
        case .bottom: .bottom
        case .bottomRight: .bottomTrailing
        }
    }

    var alignment: Alignment {
        switch self {
        case .notch, .top: .top
        case .topLeft: .topLeading
        case .topRight: .topTrailing
        case .bottomLeft: .bottomLeading
        case .bottom: .bottom
        case .bottomRight: .bottomTrailing
        }
    }

    func resolved(notch: CGSize) -> Self {
        self == .notch && (notch.width <= 0 || notch.height <= 0) ? .top : self
    }
}

struct OverlayAppearance: Equatable {
    var position = OverlayPosition.notch
    var isEnabled = true
    var showsWave = true
    var showsDot = true
    var showsTimer = true
    var showsControls = true
    var showsPreview = true
    var showsResult = true

    var hasIndicators: Bool { showsWave || showsDot || showsTimer }
    var hasRecordingContent: Bool { hasIndicators || showsControls || showsPreview }
    var previewsAudio: Bool { isEnabled && showsPreview }

    func isVisible(in phase: DictationPhase) -> Bool {
        guard isEnabled else { return false }
        switch phase {
        case .idle: return false
        case .recording, .transcribing, .correcting: return hasRecordingContent
        case .done: return showsResult
        case .failed: return hasRecordingContent || showsResult
        }
    }

    enum Preset: String, CaseIterable, Identifiable {
        case full, compact, wave

        var id: String { rawValue }
        var title: String {
            switch self {
            case .full: localized("Full")
            case .compact: localized("Compact")
            case .wave: localized("Waveform only")
            }
        }

        var symbol: String {
            switch self {
            case .full: "rectangle.and.text.magnifyingglass"
            case .compact: "capsule"
            case .wave: "waveform"
            }
        }
    }

    func using(_ preset: Preset) -> Self {
        // El aviso posterior al pegado se configura por separado en Texto y pegado.
        var next = Self(position: position, isEnabled: isEnabled, showsResult: showsResult)
        if preset != .full {
            next.showsPreview = false
        }
        if preset == .wave {
            next.showsTimer = false
            next.showsDot = false
            next.showsControls = false
        }
        return next
    }

    var preset: Preset? { Preset.allCases.first { self == using($0) } }
}

/// Valores de un instante. En Ajustes se usan datos de ejemplo, nunca el último dictado.
struct OverlaySnapshot {
    var phase: DictationPhase
    var paused = false
    var elapsed: Int?
    var levels: [Float] = []
    var text = ""
    var canCancelUpload = false
    var demoStart: Date?

    @MainActor static func sampleLevels(at seconds: Double) -> [Float] {
        (0..<AppState.levelCount).map { index in
            // Una vuelta dura dos segundos y enlaza sin saltos con la siguiente.
            let x = Double.pi * (Double(index) / 12 - seconds)
            let syllable = 0.22 + 0.71 * pow(abs(sin(x)), 1.8)
            let detail = 0.58 + 0.42 * cos(x * 10 + 0.31 * sin(x * 4))
            return Float(syllable * detail)
        }
    }
}
