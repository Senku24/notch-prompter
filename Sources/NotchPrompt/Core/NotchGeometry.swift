import CoreGraphics

/// Pure geometry for an overlay that hangs from the very top of the screen, wrapping the camera housing
/// (or the menu-bar row on a notchless display) with text starting immediately below it.
struct NotchGeometry: Equatable {
    var hasNotch: Bool
    /// Width of the camera housing (0 when none).
    var notchWidth: CGFloat
    /// Height of the top row the overlay covers: the housing height, or the menu-bar height without a notch.
    var headerHeight: CGFloat
    /// Horizontal center of the housing / top center, in screen coordinates.
    var centerX: CGFloat
    /// Screen y of the screen's top edge (the overlay is flush with it).
    var topY: CGFloat


    init(screenFrame: CGRect, visibleFrame: CGRect, safeAreaTop: CGFloat,
         auxiliaryTopLeft: CGRect?, auxiliaryTopRight: CGRect?) {
        topY = screenFrame.maxY
        if safeAreaTop > 0, let l = auxiliaryTopLeft, let r = auxiliaryTopRight {
            hasNotch = true
            headerHeight = safeAreaTop
            notchWidth = max(r.minX - l.maxX, 0)
            centerX = (l.maxX + r.minX) / 2
        } else {
            hasNotch = false
            headerHeight = max(screenFrame.maxY - visibleFrame.maxY, 24)   // menu bar row
            notchWidth = 0
            centerX = screenFrame.midX
        }
    }

    /// Where the shell comes from and goes back to: the housing itself, or the screen edge on a display without one.
    var tucked: CGSize { hasNotch ? CGSize(width: notchWidth, height: headerHeight) : CGSize(width: 120, height: 0) }

    /// Top-anchored, horizontally centered frame: header row + body.
    func frame(width: CGFloat, bodyHeight: CGFloat) -> CGRect {
        let h = headerHeight + bodyHeight
        return CGRect(x: centerX - width / 2, y: topY - h, width: width, height: h)
    }
}
