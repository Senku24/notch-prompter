import CoreGraphics

/// Pure geometry for anchoring the panel under the camera housing (or top center without one).
struct NotchGeometry: Equatable {
    var hasNotch: Bool
    /// Width of the camera housing (0 when none).
    var notchWidth: CGFloat
    /// Height of the camera housing (0 when none).
    var notchHeight: CGFloat
    /// Horizontal center of the housing / top center, in screen coordinates.
    var centerX: CGFloat
    /// Screen y of the top edge the panel hangs from.
    var topY: CGFloat

    static let collapsedPillSize = CGSize(width: 120, height: 6)

    init(screenFrame: CGRect, visibleFrame: CGRect, safeAreaTop: CGFloat,
         auxiliaryTopLeft: CGRect?, auxiliaryTopRight: CGRect?) {
        if safeAreaTop > 0, let l = auxiliaryTopLeft, let r = auxiliaryTopRight {
            hasNotch = true
            notchHeight = safeAreaTop
            notchWidth = max(r.minX - l.maxX, 0)
            centerX = (l.maxX + r.minX) / 2
            topY = screenFrame.maxY
        } else {
            hasNotch = false
            notchHeight = 0
            notchWidth = 0
            centerX = screenFrame.midX
            topY = visibleFrame.maxY      // just below the menu bar
        }
    }

    /// Fully expanded panel: full-width body hanging from `topY`; the first `notchHeight` points are the housing.
    func expandedFrame(panelWidth: CGFloat, bodyHeight: CGFloat) -> CGRect {
        let h = notchHeight + bodyHeight
        return CGRect(x: centerX - panelWidth / 2, y: topY - h, width: panelWidth, height: h)
    }

    /// Frame the expansion animation starts from: exactly the housing, or a small pill.
    var collapsedFrame: CGRect {
        let w = hasNotch ? notchWidth : Self.collapsedPillSize.width
        let h = hasNotch ? notchHeight : Self.collapsedPillSize.height
        return CGRect(x: centerX - w / 2, y: topY - h, width: w, height: h)
    }
}
