// Composes the App Store screenshots (2880×1800) from the captures the debug build makes of its own windows.
// Usage: swift scripts/store_shots.swift <container tmp folder> <output folder>
import AppKit

let root = CommandLine.arguments[1], out = CommandLine.arguments[2]
let W = 2880.0, H = 1800.0

func compose(_ name: String, _ caption: String, _ colors: [NSColor], _ body: () -> Void) {
    // No alpha channel: App Store Connect refuses screenshots that have one.
    let canvas = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    NSGraphicsContext.current = NSGraphicsContext(cgContext: canvas, flipped: false)
    NSGraphicsContext.current!.imageInterpolation = .high
    NSGradient(colors: colors)!.draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: -60)
    let style = NSMutableParagraphStyle(); style.alignment = .center
    (caption as NSString).draw(in: NSRect(x: 100, y: H - 330, width: W - 200, height: 170), withAttributes: [
        .font: NSFont.systemFont(ofSize: 116, weight: .bold), .foregroundColor: NSColor.white, .paragraphStyle: style])
    body()
    let file = CGImageDestinationCreateWithURL(URL(fileURLWithPath: "\(out)/\(name).jpg") as CFURL, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(file, canvas.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
    CGImageDestinationFinalize(file)
}

func shadow(_ blur: Double) { let s = NSShadow(); s.shadowColor = .black.withAlphaComponent(0.45); s.shadowBlurRadius = blur; s.shadowOffset = NSSize(width: 0, height: -blur / 3); s.set() }

/// The prompter hanging from the notch of a display that runs off the bottom of the picture.
func display(_ file: String) {
    let image = NSImage(contentsOfFile: "\(root)/\(file)")!, frame = NSRect(x: 340, y: -400, width: W - 680, height: H - 20)
    NSGraphicsContext.saveGraphicsState(); shadow(90)
    NSColor.black.setFill(); NSBezierPath(roundedRect: frame, xRadius: 72, yRadius: 72).fill()
    NSGraphicsContext.restoreGraphicsState()
    let screen = frame.insetBy(dx: 32, dy: 32)
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: screen, xRadius: 44, yRadius: 44).addClip()
    NSGradient(colors: [.init(red: 0.10, green: 0.16, blue: 0.34, alpha: 1), .init(red: 0.28, green: 0.38, blue: 0.62, alpha: 1), .init(red: 0.86, green: 0.62, blue: 0.56, alpha: 1)])!.draw(in: screen, angle: -75)
    let w = 1640.0, h = w * Double(image.representations[0].pixelsHigh) / Double(image.representations[0].pixelsWide)
    image.draw(in: NSRect(x: W / 2 - w / 2, y: screen.maxY - h, width: w, height: h))
    NSGraphicsContext.restoreGraphicsState()
}

func window(_ file: String, width w: Double) {
    let image = NSImage(contentsOfFile: "\(root)/\(file)")!
    let h = w * Double(image.representations[0].pixelsHigh) / Double(image.representations[0].pixelsWide)
    NSGraphicsContext.saveGraphicsState(); shadow(80)
    image.draw(in: NSRect(x: W / 2 - w / 2, y: (H - 380 - h) / 2 + 20, width: w, height: h))
    NSGraphicsContext.restoreGraphicsState()
}

let blue: [NSColor] = [.init(red: 0.13, green: 0.36, blue: 0.62, alpha: 1), .init(red: 0.10, green: 0.14, blue: 0.32, alpha: 1)]
let violet: [NSColor] = [.init(red: 0.38, green: 0.30, blue: 0.70, alpha: 1), .init(red: 0.13, green: 0.12, blue: 0.32, alpha: 1)]
// Captions come from docs/store/listing.md.
compose("1-reading", "Read just below the camera", blue) { display("snapshots-overlay/reading.png") }
compose("2-voice", "Let the script follow your voice", violet) { display("snapshots-voice/voice-12.png") }
compose("3-library", "Find any script by phrase", blue) { window("snapshots-windows/editor.png", width: 2050) }
compose("4-settings", "Choose how many lines to show", violet) { window("snapshots-windows/settings-1.png", width: 1240) }
