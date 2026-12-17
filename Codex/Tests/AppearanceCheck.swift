import AppKit
import SwiftUI

/// Capturas con datos de ejemplo en una ventana que nunca se presenta en el escritorio.
@main
struct AppearanceCheck {
    static func checkPositionMap() {
        for width in [168, 182.5, 199, 222.5, 244] {
            let size = CGSize(width: width, height: 130)
            let map = PositionMap(size: size)
            let screen = CGRect(origin: .zero, size: size)
            for position in OverlayPosition.allCases {
                let area = map.frame(for: position)
                precondition(screen.contains(area))
                for x in [area.minX + 1, area.midX, area.maxX - 1] {
                    for y in [area.minY + 1, area.midY, area.maxY - 1] {
                        precondition(map.position(at: CGPoint(x: x, y: y)) == position)
                    }
                }
                for other in OverlayPosition.allCases where other != position {
                    precondition(!area.intersects(map.frame(for: other)))
                }
            }
            // Franjas vacías por encima, entre las filas y a los lados.
            for point in [CGPoint.zero, CGPoint(x: width / 2, y: 80), CGPoint(x: width - 2, y: 103),
                          CGPoint(x: width / 2 + 31, y: 14), CGPoint(x: width / 2, y: 133)] {
                precondition(map.position(at: point) == nil)
            }
        }
        print("✓ 7 destinos independientes en 5 anchos. Los huecos no resaltan ningún botón.")
    }

    @MainActor static func main() throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        checkPositionMap()
        for icon in DockIcon.allCases {
            let name = "Sermo-" + icon.rawValue
            let url = URL(fileURLWithPath: "Codex/Resources/Finishes/\(name).png")
            guard let image = NSImage(contentsOf: url) else { exit(1) }
            image.setName(name)
        }
        let directory = URL(fileURLWithPath: "build/Codex/Appearance")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let size = CGSize(width: 575, height: 545)
        let window = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.backgroundColor = .windowBackgroundColor
        func render(_ id: String, _ appearance: OverlayAppearance, dark: Bool = true, frame: CGSize? = nil) throws {
            let size = frame ?? size
            window.setContentSize(size)
            window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            let root = AppearancePane(appearance: .constant(appearance))
                .environment(\.colorScheme, dark ? .dark : .light)
                .frame(width: size.width, height: size.height)
                .background(Color(nsColor: .windowBackgroundColor))
            let host = NSHostingView(rootView: root)
            window.contentView = host
            host.frame = NSRect(origin: .zero, size: size)
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.35))
            host.layoutSubtreeIfNeeded()
            guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { exit(1) }
            host.cacheDisplay(in: host.bounds, to: bitmap)
            precondition(host.bounds.size == size)
            try bitmap.representation(using: .png, properties: [:])!.write(to: directory.appendingPathComponent(id + ".png"))
            print("✓ \(id)  \(Int(size.width)) × \(Int(size.height))")
        }

        let full = OverlayAppearance()
        try render("Muesca", full)
        var floating = full
        floating.position = .topRight
        try render("Arriba", floating, dark: false)
        floating.position = .bottomRight
        try render("Compacto", floating.using(.compact))
        floating.position = .bottom
        try render("Onda", floating.using(.wave), dark: false)
        var timedWave = floating.using(.wave)
        timedWave.showsTimer = true
        try render("OndaConTiempo", timedWave)
        floating.position = .bottomLeft
        floating.showsTimer = false
        floating.showsControls = false
        try render("Personalizado", floating, frame: CGSize(width: 547, height: 493))
        floating.isEnabled = false
        try render("Oculto", floating)
    }
}
