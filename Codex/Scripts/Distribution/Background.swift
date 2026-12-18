import AppKit

// The two icons and their localized labels are drawn by Finder.
let size = NSSize(width: 560, height: 292)
let folder = URL(fileURLWithPath: "build/Distribution")

for scale in [1, 2] {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale,
        pixelsHigh: Int(size.height) * scale, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
    NSGradient(starting: NSColor(white: 0.94, alpha: 1), ending: .white)!
        .draw(in: NSRect(origin: .zero, size: size), angle: 90)

    let mid = size.height - 119
    for (i, height) in [5, 12, 21, 33, 17, 26, 11, 6].enumerated() {
        NSColor(white: 0.78 - CGFloat(i) * 0.065, alpha: 1).setFill()
        let bar = NSRect(x: 242 + CGFloat(i * 6), y: mid - CGFloat(height) / 2,
                         width: 3, height: CGFloat(height))
        NSBezierPath(roundedRect: bar, xRadius: 1.5, yRadius: 1.5).fill()
    }
    let arrow = NSBezierPath()
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.lineWidth = 3
    arrow.move(to: NSPoint(x: 292, y: mid))
    arrow.line(to: NSPoint(x: 317, y: mid))
    arrow.move(to: NSPoint(x: 308, y: mid + 9))
    arrow.line(to: NSPoint(x: 317, y: mid))
    arrow.line(to: NSPoint(x: 308, y: mid - 9))
    NSColor(white: 0.25, alpha: 1).setStroke()
    arrow.stroke()

    let caption = NSAttributedString(string: "Drag Sermo to Applications", attributes: [
        .font: NSFont.systemFont(ofSize: 15, weight: .medium),
        .foregroundColor: NSColor(white: 0.34, alpha: 1)
    ])
    caption.draw(at: NSPoint(x: (size.width - caption.size().width) / 2, y: 33))
    NSGraphicsContext.restoreGraphicsState()

    let name = scale == 1 ? "background.png" : "background@2x.png"
    try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
}
