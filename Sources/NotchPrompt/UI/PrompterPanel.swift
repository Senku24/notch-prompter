import AppKit
import SwiftUI

/// Borderless, non-activating panel that can never take focus and asks to be left out of screen capture.
final class PrompterPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        canHide = false                           // ⌘H puts the editor away, never the script someone is reading
        level = .statusBar                        // above the menu bar so it can cover the notch row
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        isReleasedWhenClosed = false
        sharingType = .none                       // a request, not a guarantee: macOS 15 and later may still capture it
        animationBehavior = .none
        title = L.prompter
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    /// Allow placement over the menu bar / notch row.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Hosting view that reacts to the first click even though the panel never becomes key,
/// and reports the pointer and scrolling while another app is active.
final class PrompterHostingView<Content: View>: NSHostingView<Content> {
    /// Pointer position from the top-left corner, or nil once it leaves the window.
    var onPointer: (CGPoint?) -> Void = { _ in }
    var onScroll: (NSEvent) -> Void = { _ in }
    private var area: NSTrackingArea?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area { removeTrackingArea(area) }
        let a = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(a)
        area = a
    }

    private func report(_ event: NSEvent) { onPointer(convert(event.locationInWindow, from: nil)) }
    override func mouseEntered(with event: NSEvent) { report(event) }
    override func mouseMoved(with event: NSEvent) { super.mouseMoved(with: event); report(event) }
    override func mouseExited(with event: NSEvent) { onPointer(nil) }
    override func scrollWheel(with event: NSEvent) { onScroll(event) }
}
