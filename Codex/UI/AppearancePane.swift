import SwiftUI

struct AppearancePane: View {
    @Binding var appearance: OverlayAppearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 17) {
                    VStack(spacing: 12) {
                        AppearancePreview(appearance: appearance)
                            .frame(height: min(250, max(132, proxy.size.height - 346)))
                        HStack(spacing: 12) {
                            Toggle("Mostrar panel", isOn: $appearance.isEnabled)
                                .toggleStyle(.switch).controlSize(.small)
                                .font(.body.weight(.medium))
                                .help("Los atajos y el menú siguen funcionando con el panel oculto.")
                            Spacer(minLength: 0)
                            presetPicker.disabled(!appearance.isEnabled)
                        }
                    }

                    HStack(alignment: .top, spacing: 22) {
                        PositionPicker(selection: $appearance.position)
                            .frame(width: min(244, max(168, (proxy.size.width - 64) * 0.39)))
                        elements
                    }
                    .disabled(!appearance.isEnabled)
                    .opacity(appearance.isEnabled ? 1 : 0.55)

                    DockIconPicker()
                }
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 16)
            }
        }
    }

    private var presetPicker: some View {
        HStack(spacing: 8) {
            Text("Diseño").foregroundStyle(.secondary)
            Menu {
                ForEach(OverlayAppearance.Preset.allCases) { preset in
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                            appearance = appearance.using(preset)
                        }
                    } label: {
                        Label(preset.rawValue, systemImage: appearance.preset == preset ? "checkmark" : preset.symbol)
                    }
                }
            } label: {
                Text(appearance.preset?.rawValue ?? "Personalizado")
            }
            .frame(width: 132)
            .help("Aplicar un diseño sin cambiar la posición")
            .accessibilityLabel("Diseño del panel")
            .accessibilityValue(appearance.preset?.rawValue ?? "Personalizado")
        }
    }

    private var elements: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Elementos").font(.headline).frame(height: 22)
            VStack(spacing: 0) {
                element("Onda de voz", "waveform", $appearance.showsWave)
                Divider().padding(.leading, 26)
                element("Punto rojo", "record.circle", $appearance.showsDot)
                Divider().padding(.leading, 26)
                element("Temporizador", "timer", $appearance.showsTimer)
                Divider().padding(.leading, 26)
                element("Botones de control", "pause.circle", $appearance.showsControls)
                    .help("Pausar, cancelar y terminar. Los atajos siguen activos.")
                Divider().padding(.leading, 26)
                element("Texto en directo", "text.alignleft", $appearance.showsPreview)
                    .help("Muestra un borrador local mientras hablas.")
            }
            .padding(.vertical, 3)
            .padding(.horizontal, 12)
            .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 13))
        }
    }

    private func element(_ title: String, _ symbol: String, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) {
            HStack(spacing: 9) {
                Image(systemName: symbol).frame(width: 17).foregroundStyle(.secondary).accessibilityHidden(true)
                Text(title).lineLimit(1)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .frame(height: 30)
    }
}

/// Los botones y el puntero comparten las mismas siete zonas. Entre ellas hay espacio libre.
struct PositionMap {
    let size: CGSize

    func frame(for position: OverlayPosition) -> CGRect {
        if position == .notch {
            return CGRect(x: size.width / 2 - 29, y: 0, width: 58, height: 28)
        }
        let x = 30 + position.anchor.x * (size.width - 60)
        let y = 47 + position.anchor.y * (size.height - 74)
        return CGRect(x: x - 24, y: y - 18, width: 48, height: 36)
    }

    func position(at point: CGPoint) -> OverlayPosition? {
        OverlayPosition.allCases.first { frame(for: $0).contains(point) }
    }
}

private struct PositionPicker: View {
    @Binding var selection: OverlayPosition
    @State private var hovered: OverlayPosition?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Posición").font(.headline).frame(height: 22)
            VStack(spacing: 10) {
                GeometryReader { proxy in
                    let map = PositionMap(size: proxy.size)
                    ZStack(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(screenGradient)
                            .overlay {
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(.primary.opacity(0.17), lineWidth: 1)
                            }
                        ForEach(OverlayPosition.allCases) { position in
                            let area = map.frame(for: position)
                            Button {
                                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                                    selection = position
                                }
                            } label: {
                                target(position)
                                    .frame(width: area.width, height: area.height,
                                           alignment: position == .notch ? .top : .center)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(position.title)
                            .accessibilityAddTraits(position == selection ? .isSelected : [])
                            .help(position == .notch ? "En pantallas sin muesca se muestra arriba en el centro." : position.title)
                            .offset(x: area.minX, y: area.minY)
                        }
                    }
                    .contentShape(Rectangle())
                    .onContinuousHover(coordinateSpace: .local) { phase in
                        let next: OverlayPosition?
                        if case .active(let point) = phase, enabled {
                            next = map.position(at: point)
                        } else {
                            next = nil
                        }
                        if next != hovered { hovered = next }
                    }
                }
                .frame(height: 130)
                .onChange(of: enabled) { hovered = nil }
                Text(hovered?.title ?? selection.title)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
            }
            .padding(.top, 3)
        }
    }

    private var screenGradient: LinearGradient {
        LinearGradient(colors: [
            Color.accentColor.opacity(scheme == .dark ? 0.21 : 0.10),
            Color.primary.opacity(0.045)
        ], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    @ViewBuilder private func target(_ position: OverlayPosition) -> some View {
        let selected = position == selection
        let isNotch = position == .notch
        let color = selected ? Color.accentColor : Color.primary.opacity(hovered == position ? 0.38 : 0.16)
        ZStack {
            if isNotch {
                UnevenRoundedRectangle(bottomLeadingRadius: 7, bottomTrailingRadius: 7)
                    .fill(color)
                    .frame(width: 48, height: 17)
            } else {
                Capsule().fill(color).frame(width: 34, height: 16)
            }
            if selected {
                Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
            }
        }
        .scaleEffect(hovered == position && !reduceMotion ? 1.08 : 1, anchor: isNotch ? .top : .center)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: hovered)
    }
}
