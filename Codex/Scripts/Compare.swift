import AppKit

let themes = [("ink","Tinta"), ("chalk","Cal"), ("mist","Niebla"),
              ("signal","Señal"), ("lime","Lima"), ("cobalt","Cobalto"), ("plum","Ciruela"),
              ("titanium","Titanio"), ("jade","Jade"), ("amber","Ámbar"), ("pearl","Nácar")]
let directory = URL(fileURLWithPath:"build/Codex/Iconos")
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
let choices = themes.enumerated().map { index, theme -> NSImage in
    let path = "Codex/Resources/Finishes/Sermo-\(theme.0).png"
    let source = URL(fileURLWithPath: path)
    let name = String(format: "%02d", index+1) + "-" + theme.1 + ".png"
    let png = try! Data(contentsOf: source)
    try! png.write(to: directory.appendingPathComponent(name))
    return NSImage(data: png)!
}

func sheet(dark: Bool, width: Int, height: Int, small: Bool) throws {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let ctx = NSGraphicsContext(bitmapImageRep: image)!
    NSGraphicsContext.current = ctx
    ctx.imageInterpolation = .high
    let bounds = NSRect(x:0,y:0,width:width,height:height)
    let foreground = NSColor(white:dark ? 0.96 : 0.08, alpha:1)
    let secondary = NSColor(white:dark ? 0.65 : 0.4, alpha:1)
    NSColor(white:dark ? 0.099 : 0.966, alpha:1).setFill()
    bounds.fill()
    func caption(_ value:String, _ x:CGFloat, _ y:CGFloat, _ font:NSFont, _ color:NSColor, center:Bool = false) {
        let attr: [NSAttributedString.Key:Any] = [.font: font, .foregroundColor: color]
        let measure = (value as NSString).size(withAttributes:attr)
        (value as NSString).draw(at:NSPoint(x:x-(center ? measure.width/2 : 0),y:CGFloat(height)-y-measure.height),withAttributes:attr)
    }
    if !small {
        caption("Sermo",72,45,.systemFont(ofSize:44,weight:.semibold),foreground)
        caption("Iconos para el Dock", 244,60,.systemFont(ofSize:26,weight:.regular),secondary)
        let line = NSRect(x:72, y:height-124, width:width-144, height:1)
        secondary.withAlphaComponent(0.35).setFill()
        line.fill()
    }
    for (index,icon) in choices.enumerated() {
        let columns = small ? choices.count : 4
        let row = index / columns
        let count = min(columns, choices.count - row * columns)
        let offset = CGFloat(columns - count) / 2
        let cx = (CGFloat(index % columns) + 0.5 + offset) * CGFloat(width-72)/CGFloat(columns) + 36
        let top = small ? 16 : 148 + row*340
        let size: CGFloat = small ? 76 : 268
        let box = NSRect(x:cx-size/2,y:CGFloat(height-top)-size,width:size,height:size)
        icon.draw(in:box,from:.zero,operation:.sourceOver,fraction:1)
        let num = String(format:"%02d",index+1)
        if small {
            caption(num,cx,102,.monospacedDigitSystemFont(ofSize:17, weight:.medium),secondary,center:true)
        } else {
            caption(num+"   "+themes[index].1,cx,CGFloat(top)+size+1,.systemFont(ofSize:25, weight:.medium),foreground,center:true)
        }
    }
    let file = small ? "Dock" : dark ? "Sermo-oscuro" : "Sermo-claro"
    try image.representation(using:.png,properties:[:])!.write(to:directory.appendingPathComponent(file+".png"))
}
try sheet(dark:false,width:1440,height:1190,small:false)
try sheet(dark:true,width:1440,height:1190,small:false)
try sheet(dark:true,width:1200,height:144,small:true)
