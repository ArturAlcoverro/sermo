import SwiftUI

struct AppearancePreview: View {
    let appearance: OverlayAppearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appearsActive) private var active
    @State private var start = Date()

    private var camera: CGSize {
        if let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) {
            let notch = OverlayModel.notchSize(of: screen)
            if notch.width > 0 { return notch }
        }
        // La maqueta permite previsualizar la muesca incluso en un monitor externo.
        return CGSize(width: 190, height: 32)
    }

    var body: some View {
        let layout = OverlayLayout(position: appearance.position, notch: camera)
        let visible = appearance.isVisible(in: .recording)
        ZStack {
            DesktopBackdrop()
            VStack(spacing: 0) {
                HStack(spacing: 5) {
                    Image(systemName: "apple.logo")
                    Spacer()
                    Image(systemName: "wifi")
                    Image(systemName: "battery.100percent")
                }
                .font(.system(size: 7, weight: .semibold))
                .foregroundStyle(.white.opacity(0.88))
                .padding(.horizontal, 12).frame(height: 17)
                .background(.black.opacity(0.11))
                .overlay(alignment: .top) {
                    if !layout.integrated || !visible {
                        UnevenRoundedRectangle(bottomLeadingRadius: 4, bottomTrailingRadius: 4)
                            .fill(.black).frame(width: 53, height: 12)
                    }
                }
                Spacer()
            }
            .accessibilityHidden(true)
            if visible {
                GeometryReader { proxy in
                    let scale = min(0.92, proxy.size.width / (layout.integrated ? 712 : 778))
                    let inset: CGFloat = layout.integrated ? 0 : 14
                    let vertical: CGFloat = layout.integrated ? 0 : (layout.position.anchor.y == 0 ? 27 : 14)
                    let sample = OverlaySnapshot(
                        phase: .recording, elapsed: 12,
                        levels: OverlaySnapshot.sampleLevels(at: 0.1),
                        text: localized("See you at the office tomorrow at ten…"),
                        demoStart: active && !reduceMotion ? start : nil
                    )
                    OverlayCard(layout: layout, appearance: appearance, sample: sample)
                        .scaleEffect(scale, anchor: layout.position.anchor)
                        .frame(width: proxy.size.width - 2 * inset, height: proxy.size.height - 2 * vertical,
                               alignment: layout.position.alignment)
                        .offset(x: inset, y: vertical)
                        .allowsHitTesting(false)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(localized("Overlay preview"))
                .accessibilityValue(appearance.position.title)
            } else {
                Color.black.opacity(0.24)
                VStack(spacing: 6) {
                    Image(systemName: "eye.slash").font(.title2)
                    Text(appearance.isEnabled ? localized("No elements selected") : localized("Overlay hidden")).font(.headline)
                    Text(appearance.isEnabled ? localized("Choose a layout or turn on an element.") : localized("Shortcuts and the menu bar still work."))
                        .font(.callout).opacity(0.88)
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.4), radius: 5, y: 1)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: appearance)
    }
}

/// Ilustración de escritorio de la maqueta. El panel de dictado conserva siempre su fondo negro.
private struct DesktopBackdrop: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let rect = Path(CGRect(origin: .zero, size: size))
            context.fill(rect, with: .linearGradient(Gradient(colors: [
                Color(red: 0.17, green: 0.31, blue: 0.56),
                Color(red: 0.44, green: 0.65, blue: 0.83),
                Color(red: 0.89, green: 0.81, blue: 0.76)
            ]), startPoint: .zero, endPoint: CGPoint(x: 0.12 * w, y: h)))
            context.fill(rect, with: .radialGradient(Gradient(colors: [
                Color(red: 1, green: 0.85, blue: 0.67).opacity(0.92), .clear
            ]), center: CGPoint(x: 0.78 * w, y: 0.62 * h), startRadius: 0, endRadius: 0.49 * w))

            func ridge(_ start: CGFloat, _ first: CGPoint, _ second: CGPoint, _ end: CGFloat,
                       _ light: Color, _ shade: Color, reverse: Bool = false) {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: start * h))
                path.addCurve(to: CGPoint(x: w, y: end * h),
                              control1: CGPoint(x: first.x * w, y: first.y * h),
                              control2: CGPoint(x: second.x * w, y: second.y * h))
                path.addLine(to: CGPoint(x: w, y: h))
                path.addLine(to: CGPoint(x: 0, y: h))
                path.closeSubpath()
                context.fill(path, with: .linearGradient(Gradient(colors: [light, shade]),
                    startPoint: CGPoint(x: reverse ? w : 0, y: 0.38 * h),
                    endPoint: CGPoint(x: reverse ? 0 : w, y: 1.15 * h)))
            }
            ridge(0.78, .init(x: 0.42, y: 0.26), .init(x: 0.63, y: 0.99), 0.40,
                  Color(red: 0.39, green: 0.50, blue: 0.73), Color(red: 0.84, green: 0.67, blue: 0.64))
            ridge(0.44, .init(x: 0.27, y: 0.53), .init(x: 0.42, y: 1.10), 0.54,
                  Color(red: 0.13, green: 0.29, blue: 0.49), Color(red: 0.49, green: 0.61, blue: 0.78))
            ridge(0.87, .init(x: 0.31, y: 1.34), .init(x: 0.66, y: 0.66), 0.47,
                  Color(red: 0.19, green: 0.33, blue: 0.53), Color(red: 0.36, green: 0.53, blue: 0.72), reverse: true)
            ridge(0.86, .init(x: 0.38, y: 0.59), .init(x: 0.33, y: 1.12), 0.92,
                  Color(red: 0.10, green: 0.24, blue: 0.39), Color(red: 0.20, green: 0.39, blue: 0.58))
            ridge(1.11, .init(x: 0.47, y: 0.85), .init(x: 0.67, y: 1.05), 0.65,
                  Color(red: 0.10, green: 0.23, blue: 0.37), Color(red: 0.08, green: 0.15, blue: 0.27), reverse: true)
        }
        .accessibilityHidden(true)
    }
}
