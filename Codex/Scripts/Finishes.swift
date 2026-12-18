import AppKit

// Cada acabado usa las siete cápsulas del SVG de Sermo. La iluminación se calcula
// desde la distancia al borde de cada cápsula, sin alterar la silueta original.
typealias RGB = SIMD3<Double>
func rgb(_ n: Int) -> RGB { RGB(Double(n >> 16), Double((n >> 8) & 255), Double(n & 255)) }
func clamp(_ x: Double) -> Double { max(0, min(1, x)) }
func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB { a + (b - a) * clamp(t) }
func ramp(_ a: Double, _ b: Double, _ v: Double) -> Double {
    let t = clamp((v-a)/(b-a))
    return t*t*(3-2*t)
}
func glow(_ x: Double, _ width: Double) -> Double { exp(-x*x/(width*width)) }
func noise(_ x: Int, _ y: Int) -> Double {
    var h = (x &* 0x632be59b) ^ (y &* 0x85157af5)
    h = (h ^ (h >> 16)) &* 0x45d9f3b
    return Double((h ^ (h >> 16)) & 65535) / 65535 - 0.5
}

let svg = try XMLDocument(contentsOf: URL(fileURLWithPath: "Codex/Resources/Sermo.svg"))
let bars = try svg.nodes(forXPath: "//*[local-name()='rect']").map { node -> (Double,Double,Double,Double) in
    func value(_ attr: String) -> Double { Double((node as! XMLElement).attribute(forName: attr)!.stringValue!)! * 514 / 64 }
    let r = value("rx")
    return (value("x") + r - 257, value("x") + value("width") - r - 257, value("y") + r - 257, r)
}
precondition(bars.count == 7)

func glyph(_ x: Double, _ y: Double) -> (d:Double, nx:Double, ny:Double) {
    var best = Double.infinity
    var u = 0.0, v = 0.0
    for (a,b,c,_) in bars {
        let dx = x - min(max(x, a), b), dy = y-c
        let dd = dx*dx + dy*dy
        if dd < best { best = dd; u = dx; v = dy }
    }
    let radius = bars[0].3
    return (sqrt(best)-radius, u/radius, v/radius)
}

func tile(_ x: Double, _ y: Double) -> Double {
    let a = abs(x) - 224, b = abs(y) - 224
    return sqrt(max(0,a)*max(0,a) + max(0,b)*max(0,b)) + min(max(a,b),0) - 188
}

enum Finish: String, CaseIterable {
    case ink, chalk, mist, signal, lime, cobalt, plum, titanium, jade, amber, pearl
    var fileName: String { "Sermo-" + rawValue }

    func face(_ x: Double, _ y: Double, _ grain: Double) -> RGB {
        let u = (x+412)/824, v = (y+412)/824
        let light = 0.26*u + 0.74*v
        switch self {
        case .ink: return mix(rgb(0x1a1b1d), rgb(0x030304), ramp(0,0.9,light))
        case .chalk: return mix(rgb(0xfffefa), rgb(0xe4e1d9),light) + grain*1.6
        case .mist:
            let curve = v - 0.38 + 0.5 * (u-0.18)*(u-0.18)
            let sky = mix(rgb(0xdde8f4),rgb(0x869bb6), u*0.68 + v*0.4)
            let mid = mix(sky, rgb(0x586e8b), ramp(-0.23,0.23,curve))
            return mix(mid, rgb(0xc5ddf3), ramp(-0.23,0.25, v - 0.94 + 0.46*u*u)) + grain*2
        case .signal: return mix(rgb(0xff5d32), rgb(0xe5280b), light) + grain*4
        case .lime: return mix(rgb(0xe5ff49), rgb(0xb7e911), light)
        case .cobalt:
            return mix(rgb(0x315aff),rgb(0x08119b),v) + RGB(2,20,45)*glow(u+v-0.57,0.37)
        case .plum:
            let satin = v + 0.43*u + 0.06*sin(5*u)
            return mix(rgb(0x852541),rgb(0x230719),light) + RGB(58,15,28)*glow(satin-0.35,0.25)
                + RGB(46,8,19)*glow(satin-1.28,0.15) + grain*2
        case .titanium:
            let t = u + v*0.38
            let brush = 10*noise(Int(x/100),Int(y)) + 6*noise(Int(x/40),Int(y*2)) + grain*4
            let metal = mix(rgb(0xf5f2eb),rgb(0x98989b),glow(t-0.23,0.27))
            return mix(metal,rgb(0x74767a),glow(t-1.13,0.25)) + brush - 14*v
        case .jade:
            let wave = v + 0.58*u - 0.18*sin(u*3.6)
            let body = mix(rgb(0x004438), rgb(0x001d23), 0.65*v + 0.35*u)
            return body + RGB(10,109,66)*glow(wave-0.14,0.25) + RGB(4,126,87)*glow(wave-1.12,0.25)
                + RGB(30,37,22)*glow(wave-1.3,0.07)
        case .amber:
            let backlight = glow(u-0.57,0.3)*glow(v-0.58,0.4)
            return mix(rgb(0x34251e),rgb(0x120e0c),light) + RGB(42,12,0)*backlight + grain*2
        case .pearl:
            let bend = v-u*0.55 + 0.18*cos(u*5)
            let base = mix(rgb(0xcadcd8),rgb(0xe9ccbf),ramp(-0.24,0.52,bend))
            return mix(base, rgb(0xc3b4cf),ramp(0.41,0.94,bend)) + 14*glow(bend-0.19,0.22) + grain
        }
    }

    func pixel(_ x: Double, _ y: Double, _ edge: Double) -> RGB {
        let grain = noise(Int(x), Int(y))
        let u = x/824 + 0.5, v = y/824 + 0.5
        var base = face(x,y,grain)
        let glass = self == .jade || self == .mist
        let rimLight = clamp(0.5 - 0.4*x/412 - 0.5*y/412)
        if glass {
            let matte = base
            base = mix(base, rgb(0xffffff), (0.1+rimLight*0.26)*glow(edge+22,30))
            base *= 1 - 0.40*glow(edge+7,9)
            base += (45+115*rimLight)*glow(edge+3,2.25)
            base += 33*glow(edge+12,3)
            base += 34*glow(edge+33,18)*glow(x/412-y/412-0.38,0.9)
            base += 16*ramp(0.04,-0.04,v-0.14+0.12*u)
            if self == .mist { base = mix(matte, base, 0.46) }
        } else {
            let depth = self == .ink || self == .lime || self == .signal ? 0.32 : self == .pearl ? 0.52 : 1
            base *= 1 - depth*0.27*glow(edge+3,8)*(1-rimLight)
            base += depth*rimLight*42*glow(edge+7,10)
            base += (0.35+0.65*rimLight)*45*glow(edge+2,1.7)
            if self == .titanium { base -= 22*glow(edge+11,3) }
        }

        guard abs(y) < 310 && abs(x) < 280 else { return base }
        let (d,nx,ny) = glyph(x,y)
        let lit = clamp(0.5-0.27*nx-0.5*ny)
        let shadow = glyph(x-1.8,y-7).d
        switch self {
        case .ink, .lime: break
        case .titanium, .chalk:
            base += 38*glow(d-2,2)*(1-lit)
            base *= 1-0.22*lit*glow(d,2.2)
        default:
            let power: Double = switch self {
            case .mist: 0.28
            case .pearl: 0.235
            case .cobalt, .plum: 0.34
            case .jade: 0.44
            default: 0.55
            }
            base *= 1 - power*0.53*glow(max(0,shadow),10) - power*0.34*glow(max(0,d),4)
            if self == .amber { base += RGB(60,22,1)*glow(d,19) }
        }
        guard d < 1 else { return base }
        let sheen = glow(d+2,2)*lit
        let highlight = glow(ny+0.65,0.16)*glow(nx,0.94)
        let pigment: RGB
        switch self {
        case .ink: pigment = rgb(0xfdfdfd)
        case .chalk: pigment = rgb(0x171719) + 10*v - 10*lit*glow(d,4)
        case .signal:
            pigment = mix(rgb(0xfffdf3),rgb(0xffecd4),0.4+0.5*ny) - 40*glow(d+0.8,2)*(1-lit)
        case .lime: pigment = rgb(0x14170e)
        case .cobalt, .plum:
            let t = ny + nx*0.11 + 0.2*sin(x/106 + y/120)
            let reflect = 0.63 + 0.28*glow(t+0.56,0.28) - 0.27*glow(t-0.26,0.14) + 0.28*glow(t-0.64,0.32)
            let wall = 0.13*cos(x/54 + y/145)
            let tint = self == .cobalt ? rgb(0xa6c0ff) : rgb(0xf39861)
            var metal = mix(tint*0.28, tint, (reflect+wall)*1.5)
            metal = mix(metal,rgb(0xfffdf7),ramp(0.52,1,reflect+wall))
            let satin = mix(tint, rgb(0xfffcf6), 0.47 - 0.13*ny)
            pigment = mix(satin, metal, 0.50) + 52*sheen + grain*2 - 31*(1-lit)*glow(d+1,2.4)
        case .titanium:
            let black = mix(rgb(0x101115), rgb(0x393a3d), 0.7*v+0.24*u)
            pigment = black - 23*glow(d+4,7)*lit + 24*glow(d+1,1.4)*(1-lit)
        case .mist, .jade, .amber:
            let refraction = face(x+nx*34,y+ny*76,grain)
            let tint: RGB = self == .jade ? rgb(0x8fffd0) : self == .mist ? rgb(0xf0faff) : rgb(0xff8a00)
            let body = mix(refraction, tint, self == .amber ? 0.95 : 0.61)
            let lens = 0.86 + 0.2*glow(ny+0.4,0.32) + 0.25*glow(ny-0.7,0.21)
            let specular = 120*sheen + 65*highlight + 93*glow(d+1.6,1.25)*(1-lit)
            let caustic = 83*glow(ny-0.75,0.084)*glow(nx,0.9)
            let edgeTone = body * (lens - 0.42*glow(d+4.5,3.8))
            let light = self == .amber ? RGB(1,0.88,0.48) : RGB(1,1,1)
            let polished = edgeTone + light*(specular+caustic) + light*32*glow(nx+0.6,0.31)
            pigment = self == .mist ? mix(rgb(0xf4faff), polished, 0.43) : polished
        case .pearl:
            let gloss = mix(rgb(0xfffefa),rgb(0xeee7e5),ramp(-0.22,1,ny+0.23*nx))
            pigment = gloss + 14*sheen - 14*glow(d+1,3)*(1-lit)
        }
        return mix(base, pigment, ramp(0.62,-0.62,d))
    }
}

func channel(_ c: Double) -> UInt8 { UInt8(max(0,min(255,c.rounded()))) }
func render(_ finish: Finish) throws {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bitmapFormat: [.alphaNonpremultiplied], bytesPerRow: 4096, bitsPerPixel: 32)!
    let data = image.bitmapData!
    for j in 0..<1024 {
        for i in 0..<1024 {
            let x = Double(i)-511.5, y = Double(j)-511.5
            let d = tile(x,y)
            let mask = ramp(0.7,-0.7,d)
            let shadow = 0.24*glow(max(tile(x,y-15),0),25)
            let alpha = mask+(1-mask)*shadow
            let color = mask == 0 ? RGB.zero : finish.pixel(x,y,d)*(mask/alpha)
            let p = data + j*4096 + i*4
            p[0] = channel(color.x)
            p[1] = channel(color.y)
            p[2] = channel(color.z)
            p[3] = channel(alpha*255)
        }
    }
    let dst = URL(fileURLWithPath:"Codex/Resources/Finishes/\(finish.fileName).png")
    try image.representation(using: .png, properties: [:])!.write(to:dst)
}
for finish in Finish.allCases { try render(finish) }

// El paquete usa el mismo acabado Tinta que se muestra en el selector.
let iconSet = URL(fileURLWithPath: "build/Codex/Sermo.iconset")
try FileManager.default.createDirectory(at: iconSet, withIntermediateDirectories: true)
let artwork = try Data(contentsOf: URL(fileURLWithPath: "Codex/Resources/Finishes/\(Finish.ink.fileName).png"))
let source = NSImage(data: artwork)!
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let suffix = scale == 1 ? "" : "@2x"
        let file = iconSet.appendingPathComponent("icon_\(size)x\(size)\(suffix).png")
        if pixels == 1024 {
            try artwork.write(to: file)
            continue
        }
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)!
        NSGraphicsContext.current!.imageInterpolation = .high
        source.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels), from: .zero, operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        try bitmap.representation(using: .png, properties: [:])!.write(to: file)
    }
}
