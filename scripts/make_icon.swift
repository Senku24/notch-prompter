// Generates the AppIcon PNGs. Run: swift scripts/make_icon.swift
import AppKit

/// Apple-style continuous-corner squircle (superellipse, n = 5).
func squircle(_ r: CGRect, n: CGFloat = 5) -> CGPath {
    let path = CGMutablePath()
    let steps = 360
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let c = cos(t), s = sin(t)
        let x = r.midX + (r.width / 2) * (c < 0 ? -1 : 1) * pow(abs(c), 2 / n)
        let y = r.midY + (r.height / 2) * (s < 0 ? -1 : 1) * pow(abs(s), 2 / n)
        i == 0 ? path.move(to: CGPoint(x: x, y: y)) : path.addLine(to: CGPoint(x: x, y: y))
    }
    path.closeSubpath()
    return path
}

// Brand: "The reading beam" — the camera notch emits a cone of light; three lines of script ride it,
// brightest nearest the lens, fading away. Midnight-to-violet field, cyan→pink light.
func draw(_ px: Int) -> Data {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    let cs = CGColorSpaceCreateDeviceRGB()
    let u = s / 1024
    func col(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(red: r, green: g, blue: b, alpha: a) }

    let body = CGRect(x: 100 * u, y: 100 * u, width: 824 * u, height: 824 * u)
    let shape = squircle(body)

    // Soft contact shadow under the tile
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14 * u), blur: 28 * u, color: col(0, 0, 0, 0.35))
    ctx.addPath(shape); ctx.setFillColor(col(0.05, 0.05, 0.12)); ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(shape); ctx.clip()

    // Field: deep midnight → indigo-violet
    let bg = CGGradient(colorsSpace: cs, colors: [col(0.20, 0.13, 0.46), col(0.07, 0.06, 0.22), col(0.02, 0.02, 0.09)] as CFArray, locations: [0, 0.5, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: body.minX, y: body.maxY), end: CGPoint(x: body.maxX * 0.9, y: body.minY), options: [])

    // Cone of light from the notch
    let cx = body.midX
    let cone = CGMutablePath()
    cone.move(to: CGPoint(x: cx - 90 * u, y: body.maxY - 118 * u))
    cone.addLine(to: CGPoint(x: cx + 90 * u, y: body.maxY - 118 * u))
    cone.addLine(to: CGPoint(x: cx + 400 * u, y: body.minY))
    cone.addLine(to: CGPoint(x: cx - 400 * u, y: body.minY))
    cone.closeSubpath()
    ctx.saveGState()
    ctx.addPath(cone); ctx.clip()
    let beam = CGGradient(colorsSpace: cs, colors: [col(0.45, 0.85, 1, 0.55), col(0.62, 0.50, 1, 0.22), col(1, 0.45, 0.75, 0.0)] as CFArray, locations: [0, 0.5, 1])!
    ctx.drawLinearGradient(beam, start: CGPoint(x: cx, y: body.maxY - 118 * u), end: CGPoint(x: cx, y: body.minY), options: [])
    ctx.restoreGState()

    // Script lines riding the beam (wider as they move away from the lens)
    let lines: [(y: CGFloat, w: CGFloat, a: CGFloat)] = [(690, 330, 1.0), (560, 450, 0.55), (430, 560, 0.28)]
    for l in lines {
        let r = CGRect(x: (512 - l.w / 2) * u, y: (l.y - 30) * u, width: l.w * u, height: 60 * u)
        ctx.saveGState()
        if l.a == 1.0 { ctx.setShadow(offset: .zero, blur: 46 * u, color: col(0.40, 0.88, 1, 0.95)) }
        ctx.addPath(CGPath(roundedRect: r, cornerWidth: 30 * u, cornerHeight: 30 * u, transform: nil))
        ctx.clip()
        let g = CGGradient(colorsSpace: cs, colors: [col(1, 1, 1, l.a), col(0.78, 0.95, 1, l.a)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: r.midX, y: r.maxY), end: CGPoint(x: r.midX, y: r.minY), options: [])
        ctx.restoreGState()
    }

    // The notch: black housing flush with the top edge, with a lens
    let nw = 250 * u, nh = 118 * u
    let notch = CGMutablePath()
    notch.move(to: CGPoint(x: cx - nw / 2, y: body.maxY + 2 * u))
    notch.addLine(to: CGPoint(x: cx - nw / 2, y: body.maxY - nh + 46 * u))
    notch.addQuadCurve(to: CGPoint(x: cx - nw / 2 + 46 * u, y: body.maxY - nh), control: CGPoint(x: cx - nw / 2, y: body.maxY - nh))
    notch.addLine(to: CGPoint(x: cx + nw / 2 - 46 * u, y: body.maxY - nh))
    notch.addQuadCurve(to: CGPoint(x: cx + nw / 2, y: body.maxY - nh + 46 * u), control: CGPoint(x: cx + nw / 2, y: body.maxY - nh))
    notch.addLine(to: CGPoint(x: cx + nw / 2, y: body.maxY + 2 * u))
    notch.closeSubpath()
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -6 * u), blur: 22 * u, color: col(0, 0, 0, 0.6))
    ctx.addPath(notch); ctx.setFillColor(col(0, 0, 0)); ctx.fillPath()
    ctx.restoreGState()
    // lens
    let lens = CGRect(x: cx - 17 * u, y: body.maxY - 78 * u, width: 34 * u, height: 34 * u)
    let lg = CGGradient(colorsSpace: cs, colors: [col(0.35, 0.80, 1), col(0.10, 0.12, 0.40), col(0.02, 0.02, 0.08)] as CFArray, locations: [0, 0.55, 1])!
    ctx.saveGState()
    ctx.addEllipse(in: lens); ctx.clip()
    ctx.drawRadialGradient(lg, startCenter: CGPoint(x: lens.midX - 5 * u, y: lens.midY + 6 * u), startRadius: 0,
                           endCenter: CGPoint(x: lens.midX, y: lens.midY), endRadius: 20 * u, options: [.drawsAfterEndLocation])
    ctx.restoreGState()
    ctx.setFillColor(col(1, 1, 1, 0.9))
    ctx.fillEllipse(in: CGRect(x: lens.midX - 9 * u, y: lens.midY + 4 * u, width: 8 * u, height: 8 * u))

    // Top-edge gloss + inner rim light
    let gloss = CGGradient(colorsSpace: cs, colors: [col(1, 1, 1, 0.16), col(1, 1, 1, 0)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gloss, start: CGPoint(x: 0, y: body.maxY), end: CGPoint(x: 0, y: body.midY + 120 * u), options: [])
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(shape); ctx.setStrokeColor(col(1, 1, 1, 0.18)); ctx.setLineWidth(3 * u); ctx.strokePath()
    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let dir = "Sources/NotchPrompt/Assets.xcassets/AppIcon.appiconset"
var images: [[String: String]] = []
for (pt, scale) in [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)] {
    let px = pt * scale
    let name = "icon_\(pt)x\(pt)@\(scale)x.png"
    try! draw(px).write(to: URL(fileURLWithPath: "\(dir)/\(name)"))
    images.append(["idiom": "mac", "size": "\(pt)x\(pt)", "scale": "\(scale)x", "filename": name])
}
let json = try! JSONSerialization.data(withJSONObject: ["images": images, "info": ["version": 1, "author": "xcode"]], options: [.prettyPrinted, .sortedKeys])
try! json.write(to: URL(fileURLWithPath: "\(dir)/Contents.json"))
print("icon written")
