// Generates the AppIcon PNGs. Run: swift scripts/make_icon.swift
import AppKit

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

    // Body: macOS icon grid (824pt of 1024), continuous-ish rounded square.
    let body = CGRect(x: 100 * u, y: 100 * u, width: 824 * u, height: 824 * u)
    let bodyPath = CGPath(roundedRect: body, cornerWidth: 186 * u, cornerHeight: 186 * u, transform: nil)
    ctx.saveGState()
    ctx.addPath(bodyPath); ctx.clip()
    let bg = CGGradient(colorsSpace: cs, colors: [
        CGColor(red: 0.10, green: 0.09, blue: 0.24, alpha: 1), CGColor(red: 0.03, green: 0.03, blue: 0.09, alpha: 1)] as CFArray,
        locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: body.minX, y: body.maxY), end: CGPoint(x: body.maxX, y: body.minY), options: [])
    // soft aurora glow
    let glow = CGGradient(colorsSpace: cs, colors: [
        CGColor(red: 0.35, green: 0.85, blue: 1, alpha: 0.45), CGColor(red: 0.35, green: 0.85, blue: 1, alpha: 0)] as CFArray,
        locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 512 * u, y: 640 * u), startRadius: 0,
                           endCenter: CGPoint(x: 512 * u, y: 640 * u), endRadius: 430 * u, options: [])

    // Glass panel hanging from the top edge, wrapping a black notch.
    let panel = CGRect(x: 232 * u, y: 330 * u, width: 560 * u, height: 594 * u)
    let pp = CGPath(roundedRect: panel, cornerWidth: 90 * u, cornerHeight: 90 * u, transform: nil)
    ctx.saveGState()
    ctx.addPath(pp); ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.10)); ctx.fillPath()
    ctx.addPath(pp); ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.22)); ctx.setLineWidth(3 * u); ctx.strokePath()
    ctx.restoreGState()

    // Notch
    let notch = CGRect(x: 392 * u, y: 804 * u, width: 240 * u, height: 120 * u)
    ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
    ctx.addPath(CGPath(roundedRect: notch, cornerWidth: 44 * u, cornerHeight: 44 * u, transform: nil))
    ctx.fillPath()
    ctx.fill(CGRect(x: notch.minX, y: notch.maxY - 50 * u, width: notch.width, height: 50 * u))

    // Three text lines, fading away from the reading line.
    let lines: [(CGFloat, CGFloat, CGFloat)] = [(700, 380, 1.0), (590, 300, 0.45), (490, 340, 0.2)]
    for (y, w, a) in lines {
        let r = CGRect(x: (512 - w / 2) * u, y: y * u - 26 * u, width: w * u, height: 52 * u)
        ctx.saveGState()
        if a == 1.0 { ctx.setShadow(offset: .zero, blur: 40 * u, color: CGColor(red: 0.35, green: 0.85, blue: 1, alpha: 0.9)) }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: a))
        ctx.addPath(CGPath(roundedRect: r, cornerWidth: 26 * u, cornerHeight: 26 * u, transform: nil)); ctx.fillPath()
        ctx.restoreGState()
    }
    // progress bar
    let bar = CGRect(x: 332 * u, y: 392 * u, width: 360 * u, height: 14 * u)
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.14))
    ctx.addPath(CGPath(roundedRect: bar, cornerWidth: 7 * u, cornerHeight: 7 * u, transform: nil)); ctx.fillPath()
    let fill = CGRect(x: bar.minX, y: bar.minY, width: bar.width * 0.55, height: bar.height)
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: fill, cornerWidth: 7 * u, cornerHeight: 7 * u, transform: nil)); ctx.clip()
    let g2 = CGGradient(colorsSpace: cs, colors: [CGColor(red: 0.35, green: 0.85, blue: 1, alpha: 1),
        CGColor(red: 0.65, green: 0.55, blue: 1, alpha: 1), CGColor(red: 1, green: 0.45, blue: 0.75, alpha: 1)] as CFArray, locations: [0, 0.5, 1])!
    ctx.drawLinearGradient(g2, start: CGPoint(x: fill.minX, y: 0), end: CGPoint(x: fill.maxX, y: 0), options: [])
    ctx.restoreGState()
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
