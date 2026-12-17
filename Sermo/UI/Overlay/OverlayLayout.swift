import AppKit
import SwiftUI

/// El panel transparente permanece fijo. Su contenido crece hacia el interior de la pantalla.
struct OverlayLayout: Equatable {
    static let expandedWidth: CGFloat = 580
    static let earRadius: CGFloat = 10
    static let bottomRadius: CGFloat = 24
    static let horizontalPadding: CGFloat = 20
    static let textTopSpacing: CGFloat = 6
    static let bottomPadding: CGFloat = 16
    static let maxLines = 5
    static let fadeHeight: CGFloat = 16
    static let shadowMargin: CGFloat = 24
    static let waveHeight: CGFloat = 24
    static let waveWidth: CGFloat = 96
    static let timerFont = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
    // Los dígitos monoespaciados mantienen el ancho al cambiar de segundo.
    // Solo necesitamos medirlo para reservar sitio junto a la cámara.
    private static let shortTimer = ceil(("0:00" as NSString).size(withAttributes: [.font: timerFont]).width)
    private static let longTimer = ceil(("00:00" as NSString).size(withAttributes: [.font: timerFont]).width)
    static func timerWidth(_ elapsed: Int) -> CGFloat { elapsed < 600 ? shortTimer : longTimer }
    static let textFont = NSFont.systemFont(ofSize: 14)
    static let lineSpacing: CGFloat = 3
    static var lineHeight: CGFloat { ceil(textFont.ascender - textFont.descender + textFont.leading) }
    static var maxTextHeight: CGFloat {
        lineHeight * CGFloat(maxLines) + lineSpacing * CGFloat(maxLines - 1)
    }

    static let presentAnimation = Animation.spring(duration: 0.48, bounce: 0.22)
    static let dismissAnimation = Animation.spring(duration: 0.3, bounce: 0)
    static let resizeAnimation = Animation.spring(duration: 0.32, bounce: 0.10)

    let position: OverlayPosition
    let notch: CGSize
    let bodyWidth: CGFloat

    init(position: OverlayPosition, notch: CGSize, screenWidth: CGFloat = .infinity) {
        let resolved = position.resolved(notch: notch)
        self.position = resolved
        self.notch = resolved == .notch ? notch : .zero
        // En pantallas con una cámara más ancha hay que dejar sitio para los dos laterales.
        let desired = max(Self.expandedWidth, self.notch.width + 360)
        let available = screenWidth - 2 * (Self.shadowMargin + (resolved == .notch ? Self.earRadius : 0))
        bodyWidth = min(desired, max(0, available))
    }

    var integrated: Bool { position == .notch }
    var ear: CGFloat { integrated ? Self.earRadius : 0 }
    var headerHeight: CGFloat { integrated ? max(notch.height, 30) : 42 }

    var panelSize: CGSize {
        let text = Self.textTopSpacing + Self.fadeHeight + Self.maxTextHeight + Self.bottomPadding
        return CGSize(width: bodyWidth + 2 * (ear + Self.shadowMargin),
                      height: headerHeight + text + (integrated ? 1 : 2) * Self.shadowMargin)
    }

    func panelFrame(in screen: CGRect, visible: CGRect) -> CGRect {
        let area = integrated ? screen : visible
        let size = panelSize
        let x = area.minX + (area.width - size.width) * position.anchor.x
        // AppKit mide desde abajo y SwiftUI desde arriba.
        let y = area.minY + (area.height - size.height) * (1 - position.anchor.y)
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    static func mouseRect(_ content: CGRect, in panel: CGRect) -> CGRect {
        CGRect(x: panel.minX + content.minX, y: panel.maxY - content.maxY,
               width: content.width, height: content.height)
    }

    static func barHeight(_ level: Float, maxHeight: CGFloat) -> CGFloat {
        let amplitude = min(max(CGFloat(level), 0), 1)
        return max(3, maxHeight * min(1, pow(amplitude, 0.82) * 1.10))
    }
}
