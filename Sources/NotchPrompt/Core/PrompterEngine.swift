import Foundation
import Combine

enum Speed {
    static let range = 60...240
    static let step = 10
    static let autoCloseDelay = 5.0
    static let `default` = 140
    static let hoverFactor = 0.5
    static func clamp(_ wpm: Int) -> Int { min(max(wpm, range.lowerBound), range.upperBound) }
}

/// Pure reading state machine. Progress is measured in "words" (blank lines weigh one),
/// advanced by elapsed monotonic time at the current effective rate.
/// Rules: paused wins over everything; hover = 50% of base; base is 60...240 in steps of 10.
@MainActor
final class PrompterEngine: ObservableObject {
    enum Phase: Equatable { case idle, running, finished }

    static var speedRange: ClosedRange<Int> { Speed.range }
    static var speedStep: Int { Speed.step }
    static var defaultSpeed: Int { Speed.default }
    static var hoverFactor: Double { Speed.hoverFactor }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var isPaused = false
    @Published private(set) var isHovering = false
    @Published private(set) var baseWPM: Int
    /// Words consumed so far (fractional).
    @Published private(set) var progress: Double = 0
    /// Weight (words) of each wrapped line.
    @Published private(set) var lineWeights: [Double] = []
    /// Seconds left before the overlay minimizes itself after the script ends (nil when not counting down).
    @Published private(set) var closeRemaining: Double?
    /// True once the user pressed pause during the end countdown: the overlay stays put.
    @Published private(set) var autoCloseHeld = false

    private let clock: () -> TimeInterval
    private var lastTick: TimeInterval = 0
    private var finishedAt: TimeInterval = 0

    init(baseWPM: Int = Speed.default,
         clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.baseWPM = Self.clamp(baseWPM)
        self.clock = clock
    }

    static func clamp(_ wpm: Int) -> Int { Speed.clamp(wpm) }

    var totalWeight: Double { lineWeights.reduce(0, +) }

    /// Words per minute actually applied right now.
    var effectiveWPM: Double {
        guard phase == .running, !isPaused else { return 0 }
        return Double(baseWPM) * (isHovering ? Self.hoverFactor : 1)
    }

    // MARK: Layout

    /// Replace the wrapped-line weights (e.g. after a font or width change). Progress in words is kept.
    func setLines(weights: [Double]) {
        settle()
        lineWeights = weights
        progress = min(progress, totalWeight)
        if phase == .running, !weights.isEmpty, progress >= totalWeight { finish() }
    }

    /// Fractional line index of the reading position, clamped so the final line stays in the reading slot.
    var linePosition: Double {
        guard !lineWeights.isEmpty else { return 0 }
        var remaining = progress
        for (i, w) in lineWeights.enumerated() {
            if remaining < w { return Double(i) + remaining / w }
            remaining -= w
        }
        return Double(lineWeights.count)
    }

    var displayLinePosition: Double {
        min(linePosition, Double(max(lineWeights.count - 1, 0)))
    }

    // MARK: Transport

    func start() {
        guard !lineWeights.isEmpty, totalWeight > 0 else { return }
        progress = 0
        isPaused = false
        autoCloseHeld = false
        closeRemaining = nil
        phase = .running
        lastTick = clock()
    }

    /// Cancel the end-of-script auto-minimize and keep the overlay where it is.
    func holdOpen() {
        guard phase == .finished else { return }
        autoCloseHeld = true
        closeRemaining = nil
    }

    var autoCloseDue: Bool { phase == .finished && !autoCloseHeld && closeRemaining == 0 }

    func stop() {
        settle()
        phase = .idle
        isPaused = false
        isHovering = false
        autoCloseHeld = false
        closeRemaining = nil
        progress = 0
    }

    func replay() { start() }

    func togglePause() {
        guard phase == .running else { return }
        settle()
        isPaused.toggle()
        lastTick = clock()
    }

    func setHovering(_ hovering: Bool) {
        settle()
        isHovering = hovering
    }

    func adjustSpeed(by delta: Int) {
        settle()
        baseWPM = Self.clamp(baseWPM + delta)
    }

    func setBaseSpeed(_ wpm: Int) {
        settle()
        baseWPM = Self.clamp(wpm)
    }

    /// Advance to "now". Call from the display timer.
    func tick() { settle() }

    private func settle() {
        let now = clock()
        defer { lastTick = now }
        if phase == .finished {
            if !autoCloseHeld { closeRemaining = max(0, Speed.autoCloseDelay - (now - finishedAt)) }
            return
        }
        guard phase == .running, !isPaused else { return }
        let dt = max(0, now - lastTick)
        progress += dt * effectiveWPM / 60
        if progress >= totalWeight { finish() }
    }

    private func finish() {
        progress = totalWeight
        phase = .finished
        finishedAt = clock()
        closeRemaining = Speed.autoCloseDelay
    }
}
