import SwiftUI

/// El mismo anclaje se usa para la ventana, su contenido y la vista previa.
enum OverlayPosition: String, CaseIterable, Identifiable {
    case notch, topLeft, top, topRight, bottomLeft, bottom, bottomRight
    var id: String { rawValue }

    var title: String {
        switch self {
        case .notch: "En la muesca"
        case .topLeft: "Arriba a la izquierda"
        case .top: "Arriba en el centro"
        case .topRight: "Arriba a la derecha"
        case .bottomLeft: "Abajo a la izquierda"
        case .bottom: "Abajo en el centro"
        case .bottomRight: "Abajo a la derecha"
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
        case full = "Completo"
        case compact = "Compacto"
        case wave = "Solo onda"

        var id: String { rawValue }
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
