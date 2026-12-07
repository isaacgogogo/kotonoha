import AppKit
let S: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
func C(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor { NSColor(red: r, green: g, blue: b, alpha: a) }

let inset: CGFloat = 100, rect = CGRect(x: inset, y: inset, width: S - 2*inset, height: S - 2*inset)
let shape = NSBezierPath(roundedRect: rect, xRadius: 185, yRadius: 185)
ctx.saveGState()
let sh = NSShadow(); sh.shadowBlurRadius = 28; sh.shadowOffset = NSSize(width: 0, height: -12); sh.shadowColor = NSColor.black.withAlphaComponent(0.35); sh.set()
NSColor.white.setFill(); shape.fill()
ctx.restoreGState()
shape.addClip()

// 和纸底色 + 细纤维
NSGradient(colors: [C(0.98, 0.95, 0.88), C(0.95, 0.90, 0.80)])!.draw(in: rect, angle: -90)
srand48(7)
for _ in 0..<260 {
    let p = NSBezierPath()
    let x = inset + CGFloat(drand48()) * rect.width, y = inset + CGFloat(drand48()) * rect.height
    let a = CGFloat(drand48()) * .pi, l = 10 + CGFloat(drand48()) * 40
    p.move(to: CGPoint(x: x, y: y))
    p.curve(to: CGPoint(x: x + cos(a) * l, y: y + sin(a) * l), controlPoint1: CGPoint(x: x + cos(a + 0.4) * l * 0.5, y: y + sin(a + 0.4) * l * 0.5), controlPoint2: CGPoint(x: x + cos(a - 0.3) * l * 0.7, y: y + sin(a - 0.3) * l * 0.7))
    p.lineWidth = 1.2
    C(0.62, 0.52, 0.38, 0.10 + CGFloat(drand48()) * 0.08).setStroke(); p.stroke()
}

// 朱色的日轮
C(0.87, 0.29, 0.20).setFill()
NSBezierPath(ovalIn: CGRect(x: 540, y: 560, width: 300, height: 300)).fill()

// 青海波（藍）
let indigo = C(0.12, 0.22, 0.42), indigoLight = C(0.20, 0.33, 0.56)
let waveTop: CGFloat = 330
let r: CGFloat = 78
var row = 0
var cy = waveTop
while cy > inset - r {
    let offset: CGFloat = row % 2 == 0 ? 0 : r
    var cx = inset - r + offset
    while cx < S - inset + r {
        for k in 0..<4 {
            let rr = r - CGFloat(k) * 17
            let circle = NSBezierPath(ovalIn: CGRect(x: cx - rr, y: cy - rr, width: rr * 2, height: rr * 2))
            (k % 2 == 0 ? indigo : indigoLight).setFill()
            circle.fill()
            if k < 3 {
                C(0.95, 0.92, 0.84, 0.85).setStroke()
                let ring = NSBezierPath(ovalIn: CGRect(x: cx - rr + 4, y: cy - rr + 4, width: rr * 2 - 8, height: rr * 2 - 8))
                ring.lineWidth = 3; ring.stroke()
            }
        }
        cx += r * 2
    }
    cy -= r * 0.5
    row += 1
}

// 「言」字（墨色）
let para = NSMutableParagraphStyle(); para.alignment = .center
let font = NSFont(name: "ToppanBunkyuMidashiMinchoStdN-ExtraBold", size: 330) ?? NSFont(name: "HiraMinProN-W6", size: 330)!
let ink = C(0.10, 0.09, 0.10)
ctx.saveGState()
let ts = NSShadow(); ts.shadowBlurRadius = 0; ts.shadowOffset = NSSize(width: 6, height: -6); ts.shadowColor = C(0.98, 0.95, 0.88); ts.set()
NSAttributedString(string: "言", attributes: [.font: font, .foregroundColor: ink, .paragraphStyle: para])
    .draw(in: CGRect(x: 205, y: 390, width: 440, height: 440))
ctx.restoreGState()

// 落款印章「葉」
let seal = CGRect(x: 712, y: 462, width: 104, height: 104)
C(0.80, 0.18, 0.16).setFill()
NSBezierPath(roundedRect: seal, xRadius: 12, yRadius: 12).fill()
C(0.98, 0.95, 0.88).setStroke()
let inner = NSBezierPath(roundedRect: seal.insetBy(dx: 9, dy: 9), xRadius: 6, yRadius: 6); inner.lineWidth = 4; inner.stroke()
let sealFont = NSFont(name: "Klee-Demibold", size: 70) ?? NSFont.boldSystemFont(ofSize: 70)
NSAttributedString(string: "葉", attributes: [.font: sealFont, .foregroundColor: C(0.98, 0.95, 0.88), .paragraphStyle: para])
    .draw(in: CGRect(x: seal.minX, y: seal.minY + 6, width: seal.width, height: seal.height - 4))

// 樱花
func sakura(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ rot: CGFloat) {
    ctx.saveGState(); ctx.translateBy(x: x, y: y); ctx.rotate(by: rot); ctx.scaleBy(x: s, y: s)
    for k in 0..<5 {
        ctx.saveGState(); ctx.rotate(by: CGFloat(k) * 2 * .pi / 5)
        let p = NSBezierPath()
        p.move(to: CGPoint(x: 0, y: 4))
        p.curve(to: CGPoint(x: -7, y: 46), controlPoint1: CGPoint(x: -24, y: 14), controlPoint2: CGPoint(x: -26, y: 40))
        p.line(to: CGPoint(x: 0, y: 38)); p.line(to: CGPoint(x: 7, y: 46))
        p.curve(to: CGPoint(x: 0, y: 4), controlPoint1: CGPoint(x: 26, y: 40), controlPoint2: CGPoint(x: 24, y: 14))
        NSGradient(colors: [C(0.95, 0.58, 0.68), C(1.0, 0.86, 0.90)])!.draw(in: p, angle: 90)
        ctx.restoreGState()
    }
    C(0.85, 0.35, 0.45).setFill(); NSBezierPath(ovalIn: CGRect(x: -7, y: -7, width: 14, height: 14)).fill()
    ctx.restoreGState()
}
sakura(215, 805, 1.25, 0.3)
sakura(300, 860, 0.75, 1.0)
NSGraphicsContext.restoreGraphicsState()
let out = CommandLine.arguments[1]
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
