import SwiftUI

/// The shell: hangs from the top edge of its rect like the hardware notch does, with small flares where it meets the screen edge.
struct NotchShape: Shape {
    var width: CGFloat
    var height: CGFloat
    var radius: CGFloat
    var flare: CGFloat
    /// Leave the top open, for stroking only the visible outline.
    var outlineOnly = false

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(.init(width, height), .init(radius, flare)) }
        set { width = newValue.first.first; height = newValue.first.second; radius = newValue.second.first; flare = newValue.second.second }
    }

    func path(in rect: CGRect) -> Path {
        let h = max(height, 0), r = min(max(radius, 0), h / 2, width / 2), f = min(max(flare, 0), h / 2)
        let left = rect.midX - width / 2, right = rect.midX + width / 2, top = rect.minY, bottom = rect.minY + h
        let k: CGFloat = 0.36       // rounder than a circle's corner, close to the hardware's continuous curve
        var p = Path()
        p.move(to: CGPoint(x: left - f, y: top))
        p.addQuadCurve(to: CGPoint(x: left, y: top + f), control: CGPoint(x: left, y: top))
        p.addLine(to: CGPoint(x: left, y: bottom - r))
        p.addCurve(to: CGPoint(x: left + r, y: bottom), control1: CGPoint(x: left, y: bottom - r * k), control2: CGPoint(x: left + r * k, y: bottom))
        p.addLine(to: CGPoint(x: right - r, y: bottom))
        p.addCurve(to: CGPoint(x: right, y: bottom - r), control1: CGPoint(x: right - r * k, y: bottom), control2: CGPoint(x: right, y: bottom - r * k))
        p.addLine(to: CGPoint(x: right, y: top + f))
        p.addQuadCurve(to: CGPoint(x: right + f, y: top), control: CGPoint(x: right, y: top))
        if !outlineOnly { p.closeSubpath() }
        return p
    }
}
