import AppKit

/// Easing curves (input/output 0...1; `easeOutBack` overshoots slightly for the "pop").
enum Curves {
    static func easeOutBack(_ t: Double, overshoot c1: Double = 1.1) -> Double {
        let c3 = c1 + 1, u = t - 1
        return 1 + c3 * u * u * u + c1 * u * u
    }
    static func easeOutCubic(_ t: Double) -> Double { 1 - pow(1 - t, 3) }
    static func easeInOutCubic(_ t: Double) -> Double {
        t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
    }
}

/// Drives a window's frame by hand on a 120 Hz timer. Unlike `animator().setFrame`, this runs the same
/// way for a window that was just ordered front (e.g. at launch) and can overshoot.
@MainActor
final class FrameAnimator {
    private var timer: Timer?

    var isRunning: Bool { timer != nil }

    nonisolated static func lerp(_ a: CGRect, _ b: CGRect, _ t: Double) -> CGRect {
        let k = CGFloat(t)
        return CGRect(x: a.minX + (b.minX - a.minX) * k, y: a.minY + (b.minY - a.minY) * k,
                      width: a.width + (b.width - a.width) * k, height: a.height + (b.height - a.height) * k)
    }

    /// Cancels any running animation (its completion is dropped) and animates to `target`.
    func animate(_ window: NSWindow, to target: CGRect, duration: TimeInterval,
                 curve: @escaping (Double) -> Double, completion: (@MainActor () -> Void)? = nil) {
        cancel()
        let from = window.frame
        let start = CACurrentMediaTime()
        let t = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self, weak window] timer in
            MainActor.assumeIsolated {
                guard let window else { timer.invalidate(); return }
                let p = min((CACurrentMediaTime() - start) / duration, 1)
                window.setFrame(Self.lerp(from, target, p >= 1 ? 1 : curve(p)), display: false)
                if p >= 1 {
                    timer.invalidate()
                    self?.timer = nil
                    completion?()
                }
            }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func cancel() { timer?.invalidate(); timer = nil }
}
