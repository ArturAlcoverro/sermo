import AppKit

// Reproduce el icono a todas las escalas sin depender de un editor de diseño.
// Una única geometría para los dos SVG y el icono del Finder.
let lengths = [(17,54), (7,35), (6,27), (13,51), (39,58), (24,57), (9,45)]
let bars = lengths.enumerated().map { index, pair in
    CGRect(x: CGFloat(pair.0), y: 1.5 + CGFloat(index) * 9, width: CGFloat(pair.1 - pair.0), height: 7)
}
let rects = bars.map { bar in
    "    <rect x=\"\(bar.minX)\" y=\"\(bar.minY)\" width=\"\(bar.width)\" height=\"\(bar.height)\" rx=\"\(bar.height/2)\"/>"
}.joined(separator: "\n")

let gradient = """
  <defs>
    <linearGradient id="wave" gradientUnits="userSpaceOnUse" x1="14" y1="4" x2="50" y2="60">
      <stop stop-color="#C2D3E5"/>
      <stop offset=".5" stop-color="#586E8B"/>
      <stop offset="1" stop-color="#A4BDD6"/>
    </linearGradient>
  </defs>
"""

func svg(template: Bool) -> String {
    """
    <svg xmlns="http://www.w3.org/2000/svg" width="\(template ? 16 : 512)" height="\(template ? 16 : 512)" viewBox="0 0 64 64">
    \(template ? "" : gradient)
      <g fill="\(template ? "#000000" : "url(#wave)")">
    \(rects)
      </g>
    </svg>
    """
}
let resources = URL(fileURLWithPath: "Codex/Resources")
let artwork = resources.appendingPathComponent("Sermo.svg")
try svg(template: false).write(to: artwork, atomically: true, encoding: .utf8)
try svg(template: true).write(to: resources.appendingPathComponent("Assets.xcassets/SermoMenu.imageset/Sermo.svg"),
                              atomically: true, encoding: .utf8)
