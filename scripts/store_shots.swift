// Composes the App Store screenshots (2880×1800) from the captures the debug build makes of its own windows.
// Usage: swift scripts/store_shots.swift <folder with the captures> <output folder>
import AppKit

let root = CommandLine.arguments[1], out = CommandLine.arguments[2]
let W = 2880.0, H = 1800.0

func text(_ s: String, _ size: Double, _ weight: NSFont.Weight, _ color: NSColor, in r: NSRect, centered: Bool = false) {
    let style = NSMutableParagraphStyle(); style.alignment = centered ? .center : .left; style.lineHeightMultiple = 1.12
    (s as NSString).draw(in: r, withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: style])
}

func compose(_ name: String, _ caption: String, small: String? = nil, _ colors: [NSColor], _ body: () -> Void) {
    // No alpha channel: App Store Connect refuses screenshots that have one.
    let canvas = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    NSGraphicsContext.current = NSGraphicsContext(cgContext: canvas, flipped: false)
    NSGraphicsContext.current!.imageInterpolation = .high
    NSGradient(colors: colors)!.draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: -60)
    text(caption, 136, .bold, .white, in: NSRect(x: 60, y: H - 300, width: W - 120, height: 190), centered: true)
    if let small { text(small, 56, .medium, .white.withAlphaComponent(0.8), in: NSRect(x: 60, y: H - 382, width: W - 120, height: 90), centered: true) }
    body()
    let file = CGImageDestinationCreateWithURL(URL(fileURLWithPath: "\(out)/\(name).jpg") as CFURL, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(file, canvas.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
    CGImageDestinationFinalize(file)
}

func shadow(_ blur: Double) { let s = NSShadow(); s.shadowColor = .black.withAlphaComponent(0.45); s.shadowBlurRadius = blur; s.shadowOffset = NSSize(width: 0, height: -blur / 3); s.set() }

func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> NSColor { .init(red: r, green: g, blue: b, alpha: a) }
func fill(_ r: NSRect, _ radius: Double, _ color: NSColor) { color.setFill(); NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius).fill() }
func clipped(_ r: NSRect, _ radius: Double, _ draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState(); NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius).addClip(); draw(); NSGraphicsContext.restoreGraphicsState()
}
func load(_ file: String) -> (image: NSImage, ratio: Double) {
    let image = NSImage(contentsOfFile: "\(root)/\(file)")!, rep = image.representations[0]
    image.size = NSSize(width: rep.pixelsWide, height: rep.pixelsHigh)
    return (image, Double(rep.pixelsHigh) / Double(rep.pixelsWide))
}

/// The prompter hanging from the notch of a display that runs off the bottom of the picture, above whatever `scene` draws.
func display(_ file: String, top: Double = 380, side: Double = 250, prompter w: Double, scene: (NSRect) -> Void) {
    let (image, ratio) = load(file), frame = NSRect(x: side, y: -300, width: W - 2 * side, height: H - top + 300)
    NSGraphicsContext.saveGraphicsState(); shadow(90); fill(frame, 76, .black); NSGraphicsContext.restoreGraphicsState()
    let screen = frame.insetBy(dx: 30, dy: 30)
    clipped(screen, 48) {
        scene(screen)
        image.draw(in: NSRect(x: W / 2 - w / 2, y: screen.maxY - w * ratio, width: w, height: w * ratio))
    }
}

/// An invented video call: three people, no real app.
func call(_ r: NSRect) {
    fill(r, 0, rgb(0.07, 0.08, 0.12))
    let people: [(String, NSColor, NSColor, NSColor, NSColor)] = [
        ("Maya", rgb(0.95, 0.72, 0.52), rgb(0.80, 0.42, 0.38), rgb(0.55, 0.34, 0.24), rgb(0.98, 0.93, 0.86)),
        ("Leo", rgb(0.46, 0.72, 0.86), rgb(0.20, 0.40, 0.66), rgb(0.93, 0.76, 0.62), rgb(0.12, 0.20, 0.36)),
        ("Priya", rgb(0.62, 0.80, 0.62), rgb(0.22, 0.50, 0.46), rgb(0.70, 0.48, 0.34), rgb(0.96, 0.78, 0.32))]
    let gap = 28.0, w = (r.width - gap * 4) / 3, h = 1040.0, y = 40.0
    for (i, p) in people.enumerated() {
        let tile = NSRect(x: r.minX + gap + Double(i) * (w + gap), y: y, width: w, height: h)
        clipped(tile, 36) {
            NSGradient(colors: [p.1, p.2])!.draw(in: tile, angle: -70)
            let cx = tile.midX, head = 118.0, cy = tile.minY + 330
            let hair = i == 1 ? rgb(0.30, 0.19, 0.12) : rgb(0.13, 0.09, 0.09)
            if i != 1 { fill(NSRect(x: cx - head - 26, y: cy - 190, width: 2 * head + 52, height: 350), 140, hair) }        // long hair
            fill(NSRect(x: cx - 270, y: tile.minY - 260, width: 540, height: 430), 190, p.4)                               // shoulders
            fill(NSRect(x: cx - 48, y: cy - 190, width: 96, height: 140), 40, p.3.blended(withFraction: 0.12, of: .black)!)
            clipped(NSRect(x: cx - head, y: cy - head * 1.2, width: 2 * head, height: head * 2.4), head) {
                fill(NSRect(x: cx - head, y: cy - head * 1.2, width: 2 * head, height: head * 2.4), 0, p.3)
                fill(NSRect(x: cx - head * 1.3, y: cy + head * 0.52, width: head * 2.6, height: head), 40, hair)
            }
            for dx in [-44.0, 44] { fill(NSRect(x: cx + dx - 10, y: cy - 4, width: 20, height: 24), 10, rgb(0.13, 0.09, 0.09)) }
            let smile = NSBezierPath(); smile.lineWidth = 9; smile.lineCapStyle = .round
            smile.appendArc(withCenter: NSPoint(x: cx, y: cy - 34), radius: 42, startAngle: 205, endAngle: 335); rgb(0.35, 0.13, 0.12).setStroke(); smile.stroke()
            fill(NSRect(x: tile.minX + 26, y: tile.minY + 26, width: 60 + 26 * Double(p.0.count), height: 66), 33, .black.withAlphaComponent(0.45))
            text(p.0, 38, .semibold, .white, in: NSRect(x: tile.minX + 54, y: tile.minY + 22, width: 300, height: 62))
        }
    }
}

/// Someone's document, with the insertion point in it.
func document(_ r: NSRect) {
    NSGradient(colors: [rgb(0.16, 0.22, 0.46), rgb(0.46, 0.40, 0.70), rgb(0.90, 0.62, 0.58)])!.draw(in: r, angle: -75)
    let page = NSRect(x: r.minX + 210, y: -80, width: r.width - 420, height: 1180), ink = rgb(0.13, 0.14, 0.18)
    NSGraphicsContext.saveGraphicsState(); shadow(60); fill(page, 30, .white); NSGraphicsContext.restoreGraphicsState()
    text("Launch notes", 84, .bold, ink, in: NSRect(x: page.minX + 130, y: 450, width: 1200, height: 130))
    let lines = ["Questions from the call", "•  Can we export the weekly report?", "•  Who gets access first?", "•  Send the summary by Frid"]
    for (i, l) in lines.enumerated() { text(l, 54, i == 0 ? .semibold : .regular, ink, in: NSRect(x: page.minX + 130, y: 352 - Double(i) * 92, width: 1500, height: 80)) }
    let end = (lines[3] as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 54)]).width
    fill(NSRect(x: page.minX + 136 + end, y: 88, width: 6, height: 66), 3, rgb(0.10, 0.45, 1))
}

/// A quiet desktop with the sound of a voice.
func voice(_ r: NSRect) {
    NSGradient(colors: [rgb(0.09, 0.10, 0.26), rgb(0.27, 0.20, 0.52), rgb(0.50, 0.32, 0.62)])!.draw(in: r, angle: -80)
    let n = 57, step = 40.0
    for i in 0..<n {
        let x = Double(i - n / 2), h = 30 + 250 * exp(-x * x / 260) * (0.35 + 0.65 * abs(sin(x * 0.9) * cos(x * 0.37)))
        fill(NSRect(x: W / 2 + x * step - 9, y: 250 - h / 2, width: 18, height: h), 9, NSGradient(colors: [rgb(0.42, 0.82, 1), rgb(0.76, 0.56, 1)])!.interpolatedColor(atLocation: Double(i) / Double(n - 1)))
    }
}

/// A window, and one part of it enlarged so it can be read in a small picture. `part` is in pixels of the capture, from its top left.
func window(_ file: String, width w: Double, y: Double, part: NSRect? = nil, scale: Double = 1, at: NSPoint = .zero) {
    let (image, ratio) = load(file)
    NSGraphicsContext.saveGraphicsState(); shadow(80)
    image.draw(in: NSRect(x: W / 2 - w / 2, y: y, width: w, height: w * ratio)); NSGraphicsContext.restoreGraphicsState()
    guard let part else { return }
    let r = NSRect(x: at.x, y: at.y, width: part.width * scale, height: part.height * scale)
    NSGraphicsContext.saveGraphicsState(); shadow(90); fill(r, 44, .black); NSGraphicsContext.restoreGraphicsState()
    clipped(r, 44) { image.draw(in: r, from: NSRect(x: part.minX, y: image.size.height - part.maxY, width: part.width, height: part.height), operation: .copy, fraction: 1) }
    let edge = NSBezierPath(roundedRect: r.insetBy(dx: 2, dy: 2), xRadius: 42, yRadius: 42); edge.lineWidth = 4; NSColor.white.withAlphaComponent(0.35).setStroke(); edge.stroke()
}

let blue = [rgb(0.13, 0.36, 0.62), rgb(0.10, 0.14, 0.32)], violet = [rgb(0.38, 0.30, 0.70), rgb(0.13, 0.12, 0.32)]
// Captions come from docs/store/listing.md.
compose("1-call", "Read just below the camera", blue) { display("reading.png", prompter: 2060, scene: call) }
compose("2-voice", "It follows your voice", small: "Optional on macOS 26 or later", violet) { display("voice.png", top: 450, side: 60, prompter: 2560, scene: voice) }
compose("3-length", "Set a length. Stay on time", blue) {
    window("length.png", width: 2000, y: 150, part: NSRect(x: 484, y: 1062, width: 810, height: 92), scale: 2.75, at: NSPoint(x: 326, y: 110))
}
compose("4-typing", "Keep typing while you read", violet) { display("reading.png", prompter: 1700, scene: document) }
compose("5-search", "Find a script by phrase", blue) {
    window("search.png", width: 2000, y: 100, part: NSRect(x: 8, y: 108, width: 446, height: 208), scale: 2.5, at: NSPoint(x: 230, y: 250))
}
compose("6-lines", "Show two to five lines", violet) { window("settings.png", width: 1340, y: 60) }
