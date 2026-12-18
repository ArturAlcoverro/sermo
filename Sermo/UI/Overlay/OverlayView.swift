import AppKit
import QuartzCore
import SwiftUI

struct OverlayActions {
    var togglePause: () -> Void = {}
    var cancel: () -> Void = {}
    var finish: () -> Void = {}
}

private enum ControlsBounds: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

struct OverlayView: View {
    @AppStorage(AppLanguage.preference) private var appLanguage = AppLanguage.english
    @ObservedObject var state: AppState
    @ObservedObject var model: OverlayModel
    let actions: OverlayActions

    var body: some View {
        let layout = model.layout
        let sample = OverlaySnapshot(phase: state.phase, paused: state.isPaused, elapsed: model.elapsed,
                                     levels: state.levels, text: state.liveText, canCancelUpload: model.canCancelUpload)
        OverlayCard(layout: layout, appearance: model.appearance, sample: sample,
                    presented: model.presented, actions: actions, geometry: model)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: layout.position.alignment)
            .padding(.horizontal, OverlayLayout.shadowMargin)
            .padding(.vertical, layout.integrated ? 0 : OverlayLayout.shadowMargin)
            .overlayPreferenceValue(ControlsBounds.self) { anchor in
                GeometryReader { proxy in
                    let rect = anchor.map { proxy[$0] } ?? .zero
                    Color.clear.onChange(of: rect, initial: true) { _, value in model.controlsFrame = value }
                }
                .allowsHitTesting(false)
            }
            .coordinateSpace(name: "overlayPanel")
            .environment(\.locale, appLanguage.locale)
            .id(appLanguage)
    }
}

/// Una única vista para el dictado real y la vista previa de Apariencia.
struct OverlayCard: View {
    let layout: OverlayLayout
    let appearance: OverlayAppearance
    let sample: OverlaySnapshot
    var presented = true
    var actions = OverlayActions()
    var geometry: OverlayModel?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var recording: Bool { sample.phase == .recording }
    private var processing: Bool { sample.phase == .transcribing || sample.phase == .correcting }
    private var timer: Int? { recording && appearance.showsTimer ? sample.elapsed : nil }
    private var hasLeading: Bool {
        !processing && (appearance.showsDot || appearance.showsWave || timer != nil)
    }
    private var hasTrailing: Bool { !recording || appearance.showsControls }
    private var hasHeader: Bool { layout.integrated || hasLeading || hasTrailing }

    private var showsText: Bool {
        switch sample.phase {
        case .recording: appearance.showsPreview
        case .transcribing, .correcting: false
        case .done: appearance.showsResult && !sample.text.isEmpty
        case .failed: true
        case .idle: false
        }
    }

    private var displayedText: String {
        if case .failed(let message) = sample.phase { return message }
        return sample.text
    }

    private var compact: Bool { !layout.integrated && !showsText }

    private var trailingInset: CGFloat {
        if hasTrailing && appearance.showsControls { return 10 }
        // El último dígito incluye un punto transparente a la derecha.
        return !hasTrailing && timer != nil ? 15 : 16
    }

    // Con un solo grupo en la muesca, la otra ala se repliega hasta el borde de la cámara.
    private var wings: (left: CGFloat, right: CGFloat) {
        let side = (layout.bodyWidth - layout.notch.width) / 2
        guard layout.integrated, !showsText else { return (side, side) }
        if processing { return (10, 54) }
        let indicators: [CGFloat] = [
            appearance.showsDot ? 7 : 0,
            appearance.showsWave ? OverlayLayout.waveWidth : 0,
            timer.map(OverlayLayout.timerWidth) ?? 0
        ].filter { $0 > 0 }
        let group = indicators.reduce(0, +) + 9 * CGFloat(max(0, indicators.count - 1))
        let left = hasLeading ? min(side, group + 30) : 10
        let right = hasTrailing ? (recording ? 110 : side) : 10
        return (left, right)
    }

    private var width: CGFloat? {
        if compact { return nil }
        if layout.integrated { return wings.left + layout.notch.width + wings.right }
        return layout.bodyWidth
    }

    var body: some View {
        let shape = IslandShape(earRadius: layout.ear, bottomRadius: compact ? 21 : OverlayLayout.bottomRadius)
        let offset = layout.integrated ? (wings.right - wings.left) / 2 : 0
        VStack(alignment: .leading, spacing: 0) {
            if hasHeader {
                header.frame(height: layout.headerHeight)
            }
            if showsText {
                LiveText(text: displayedText, placeholder: sample.paused ? localized("Paused") : localized("Listening…"))
                    .padding(.top, hasHeader ? (layout.integrated ? OverlayLayout.textTopSpacing : 0) : 14)
                    .padding(.bottom, OverlayLayout.bottomPadding)
                    .padding(.horizontal, OverlayLayout.horizontalPadding)
                    .transition(.opacity)
            }
        }
        .frame(width: width)
        .fixedSize(horizontal: compact, vertical: true)
        .opacity(presented ? 1 : 0)
        .blur(radius: presented || reduceMotion ? 0 : 6)
        .frame(width: !presented && layout.integrated ? layout.notch.width : nil,
               height: !presented && layout.integrated ? 0 : nil, alignment: .top)
        .padding(.horizontal, layout.ear)
        .foregroundStyle(.white)
        .background(shape.fill(.black))
        .overlay {
            if !layout.integrated {
                RoundedRectangle(cornerRadius: compact ? 21 : OverlayLayout.bottomRadius,
                                 style: compact ? .circular : .continuous)
                    .strokeBorder(.white.opacity(0.13), lineWidth: 0.7)
            }
        }
        .clipShape(shape)
        .shadow(color: .black.opacity(presented ? 0.32 : 0), radius: 11, y: 5)
        .scaleEffect(presented || layout.integrated || reduceMotion ? 1 : 0.88, anchor: layout.position.anchor)
        .opacity(presented || layout.integrated ? 1 : 0)
        .animation(reduceMotion ? nil : OverlayLayout.resizeAnimation, value: showsText)
        .animation(reduceMotion ? nil : OverlayLayout.resizeAnimation, value: processing)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("overlayPanel")) } action: {
            geometry?.islandFrame = $0
        }
        .offset(x: offset)
    }

    @ViewBuilder private var header: some View {
        if layout.integrated {
            let sides = wings
            HStack(spacing: 0) {
                if hasLeading {
                    leading
                        .padding(.leading, OverlayLayout.horizontalPadding)
                        .frame(width: sides.left, alignment: .leading)
                } else {
                    Color.clear.frame(width: sides.left)
                }
                Color.clear.frame(width: layout.notch.width)
                trailing
                    .padding(.trailing, hasTrailing ? OverlayLayout.horizontalPadding : 0)
                    .frame(width: sides.right, alignment: .trailing)
            }
        } else if processing {
            status.frame(width: layout.headerHeight)
        } else if compact {
            HStack(spacing: 14) {
                if hasLeading { leading }
                if hasTrailing { trailing }
            }
            .padding(.leading, hasLeading ? 16 : 12)
            .padding(.trailing, trailingInset)
        } else {
            HStack(spacing: 0) {
                if hasLeading { leading }
                Spacer(minLength: 0)
                if hasTrailing { trailing }
            }
            .padding(.horizontal, OverlayLayout.horizontalPadding)
        }
    }

    private var leading: some View {
        HStack(spacing: 9) {
            if appearance.showsDot {
                Circle()
                    .fill(recording ? (sample.paused ? Color.orange : Color.red) : Color.white.opacity(0.25))
                    .frame(width: 7, height: 7)
                    .accessibilityLabel(sample.paused ? localized("Paused") : localized("Recording"))
                    .accessibilityHidden(!recording)
            }
            if appearance.showsWave {
                Waveform(levels: recording && !sample.paused ? sample.levels : Array(repeating: 0, count: AppState.levelCount),
                         demoStart: sample.demoStart)
                    .frame(width: OverlayLayout.waveWidth, height: OverlayLayout.waveHeight)
                    .accessibilityHidden(true)
            }
            if let elapsed = timer {
                if let start = sample.demoStart {
                    TimelineView(.periodic(from: start, by: 1)) { tick in
                        let seconds = max(0, Int(tick.date.timeIntervalSince(start)))
                        timerLabel(elapsed + seconds % 48)
                    }
                } else {
                    timerLabel(elapsed)
                }
            }
        }
    }

    private func timerLabel(_ elapsed: Int) -> some View {
        Text(String(format: "%d:%02d", elapsed / 60, elapsed % 60))
            .font(Font(OverlayLayout.timerFont))
            .foregroundStyle(elapsed >= 540 ? .orange : .white.opacity(0.76))
            .fixedSize()
    }

    @ViewBuilder private var trailing: some View {
        if recording {
            if appearance.showsControls {
                HStack(spacing: 4) {
                    IconButton(systemName: sample.paused ? "play.fill" : "pause.fill",
                               help: sample.paused ? localized("Resume") : localized("Pause"), action: actions.togglePause)
                    IconButton(systemName: "xmark", help: localized("Cancel (Esc)"), action: actions.cancel)
                    IconButton(systemName: "checkmark", help: localized("Finish Dictation"), action: actions.finish)
                }
                .anchorPreference(key: ControlsBounds.self, value: .bounds) { $0 }
            }
        } else {
            status
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(1)
        }
    }

    @ViewBuilder private var status: some View {
        switch sample.phase {
        case .transcribing, .correcting:
            if appearance.showsControls && sample.canCancelUpload && sample.phase == .transcribing {
                CancelableProgress(cancel: actions.cancel)
                    .anchorPreference(key: ControlsBounds.self, value: .bounds) { $0 }
            } else {
                ProgressIndicator().accessibilityLabel(sample.phase == .transcribing ? localized("Transcribing") : localized("Correcting"))
            }
        case .done(let pasted):
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                Text(pasted ? localized("Pasted") : localized("Copied"))
            }
        case .failed:
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
                Text(localized("Notice"))
            }
        case .recording, .idle:
            EmptyView()
        }
    }
}

private struct ProgressIndicator: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // La luminosidad permanece constante aunque el panel no tenga el foco.
        TimelineView(.animation(minimumInterval: 1.0 / 12, paused: reduceMotion)) { tick in
            let step = Int(tick.date.timeIntervalSinceReferenceDate * 12) % 8
            Canvas { context, size in
                context.translateBy(x: size.width / 2, y: size.height / 2)
                context.rotate(by: .degrees(Double(step) * 45))
                let spoke = Path(roundedRect: CGRect(x: -1, y: -8.5, width: 2, height: 5), cornerRadius: 1)
                for index in 0..<8 {
                    context.fill(spoke, with: .color(.white.opacity(1 - Double(index) * 0.11)))
                    context.rotate(by: .degrees(-45))
                }
            }
        }
        .frame(width: 24, height: 24)
        .accessibilityElement(children: .ignore)
    }
}

/// El mismo espacio permite cancelar con el ratón cuando los controles están activos.
private struct CancelableProgress: View {
    let cancel: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: cancel) {
            ZStack {
                ProgressIndicator().opacity(hovering ? 0 : 1)
                if hovering {
                    Circle().fill(.white.opacity(0.16))
                    Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                }
            }
            .frame(width: 24, height: 24)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(localized("Cancel transcription"))
        .help(localized("Cancel transcription (Esc)"))
    }
}

/// El primer clic funciona incluso si el foco está en otra aplicación.
private struct IconButton: View {
    let systemName: String
    let help: String
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(hovering ? 1 : 0.7))
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.white.opacity(hovering ? 0.16 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(help)
        .help(help)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

/// Forma del notch: arriba, los bordes se curvan hacia fuera para fundirse con el borde de la pantalla
/// (las "orejas"); abajo, esquinas redondeadas. El cuerpo ocupa el ancho menos las dos orejas.
private struct IslandShape: Shape {
    var earRadius: CGFloat
    var bottomRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        if earRadius == 0 {
            if rect.height <= 2 * bottomRadius || rect.width <= 2 * bottomRadius {
                return Capsule().path(in: rect)
            }
            return RoundedRectangle(cornerRadius: bottomRadius, style: .continuous).path(in: rect)
        }
        let ear = max(0, min(earRadius, rect.width / 2, rect.height))
        let radius = max(0, min(bottomRadius, (rect.width - ear * 2) / 2, rect.height - ear))
        let left = rect.minX + ear
        let right = rect.maxX - ear
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: left, y: rect.minY + ear), control: CGPoint(x: left, y: rect.minY))
        path.addLine(to: CGPoint(x: left, y: rect.maxY - radius))
        path.addQuadCurve(to: CGPoint(x: left + radius, y: rect.maxY), control: CGPoint(x: left, y: rect.maxY))
        path.addLine(to: CGPoint(x: right - radius, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: right, y: rect.maxY - radius), control: CGPoint(x: right, y: rect.maxY))
        path.addLine(to: CGPoint(x: right, y: rect.minY + ear))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: right, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

/// Texto que crece de una línea hasta `OverlayLayout.maxLines` y a partir de ahí hace scroll, siempre pegado al final.
/// Cuando ya no cabe, se abre encima una franja extra en la que se difumina la línea anterior, sin tapar
/// ninguna de las que se leen enteras.
private struct LiveText: View {
    let text: String
    let placeholder: String

    @State private var contentHeight: CGFloat = OverlayLayout.lineHeight

    private var overflows: Bool { contentHeight > OverlayLayout.maxTextHeight + 1 }

    private var visibleHeight: CGFloat {
        overflows
            ? OverlayLayout.maxTextHeight + OverlayLayout.fadeHeight
            : max(contentHeight, OverlayLayout.lineHeight)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    Text(text.isEmpty ? placeholder : text)
                        .font(Font(OverlayLayout.textFont))
                        .lineSpacing(OverlayLayout.lineSpacing)
                        .foregroundStyle(text.isEmpty ? .white.opacity(0.4) : .white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .background(
                            GeometryReader { geo in
                                Color.clear.preference(key: ContentHeightKey.self, value: geo.size.height)
                            })
                    Color.clear.frame(height: 0).id(Self.bottomID)
                }
            }
            .scrollDisabled(!overflows)
            .frame(height: visibleHeight)
            .mask(fadeMask)
            .onPreferenceChange(ContentHeightKey.self) { contentHeight = $0 }
            .onChange(of: text) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
            .onChange(of: contentHeight) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
            .animation(OverlayLayout.resizeAnimation, value: visibleHeight)
        }
    }

    private var fadeMask: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.black.opacity(0), .black], startPoint: .top, endPoint: .bottom)
                .frame(height: overflows ? OverlayLayout.fadeHeight : 0)
            Color.black
        }
    }

    private static let bottomID = "bottom"
}

private struct ContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct Waveform: View {
    let levels: [Float]
    let demoStart: Date?

    var body: some View {
        if demoStart != nil {
            SampleWave()
        } else {
            Canvas { context, size in
                context.fill(Self.path(levels, size: size), with: .color(.white.opacity(0.92)))
            }
        }
    }

    // Un único trazado para toda la onda. Las muestras no provocan 28 cambios de tamaño en SwiftUI.
    static func path(_ values: [Float], size: CGSize) -> Path {
        let count = CGFloat(max(1, values.count))
        let gap: CGFloat = 2
        let width = max(1, (size.width - gap * (count - 1)) / count)
        let corner = CGSize(width: width / 2, height: width / 2)
        var path = Path()
        for (index, level) in values.enumerated() {
            let height = OverlayLayout.barHeight(level, maxHeight: size.height)
            let rect = CGRect(x: CGFloat(index) * (width + gap), y: (size.height - height) / 2,
                              width: width, height: height)
            path.addRoundedRect(in: rect, cornerSize: corner, style: .circular)
        }
        return path
    }
}

/// Solo en la maqueta de Ajustes. Core Animation interpola los trazados precalculados
/// sin pedir a SwiftUI que actualice la ventana en cada fotograma.
private struct SampleWave: NSViewRepresentable {
    private static let size = CGSize(width: OverlayLayout.waveWidth, height: OverlayLayout.waveHeight)
    private static let paths = (0...48).map { frame in
        Waveform.path(OverlaySnapshot.sampleLevels(at: Double(frame) / 24), size: size).cgPath
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: CGRect(origin: .zero, size: Self.size))
        let layer = CAShapeLayer()
        layer.path = Self.paths[0]
        layer.fillColor = NSColor.white.withAlphaComponent(0.92).cgColor
        view.layer = layer
        view.wantsLayer = true
        let loop = CAKeyframeAnimation(keyPath: "path")
        loop.values = Self.paths
        loop.duration = 2
        loop.repeatCount = .infinity
        layer.add(loop, forKey: "sampleWave")
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
