import Foundation
import Observation

enum Speed {
    static let range = 60...240
    static let step = 10
    static let autoCloseDelay = 5.0
    static let `default` = 140
    static let hoverFactor = 0.5
    static func clamp(_ wpm: Int) -> Int { min(max(wpm, range.lowerBound), range.upperBound) }
}

/// Pure reading state machine. Progress is measured in "words" (blank lines weigh one).
/// Two pacers drive it: the clock (base speed, halved on hover) or the reader's voice (`follow`), which only ever moves on matched words.
/// Pause wins over everything.
@MainActor @Observable
final class PrompterEngine {
    enum Phase: Equatable { case idle, countdown, running, finished }

    private(set) var phase: Phase = .idle
    private(set) var isPaused = false
    private(set) var isHovering = false
    private(set) var baseWPM: Int
    /// Words consumed so far (fractional).
    private(set) var progress: Double = 0
    /// Weight (words) of each wrapped line.
    private(set) var lineWeights: [Double] = []
    private(set) var totalWeight: Double = 0
    /// Whole seconds left before reading starts.
    private(set) var countdown = 0
    /// Seconds left before the overlay minimizes itself after the script ends (nil when not counting down).
    private(set) var closeRemaining: Double?
    /// True once the user chose to keep the overlay open at the end.
    private(set) var autoCloseHeld = false
    /// The user is moving through the script by hand; pacing waits.
    private(set) var isScrubbing = false
    /// Voice paces the script instead of the clock.
    var followsVoice = false { didSet { settle(); target = progress; rate = 0 } }

    @ObservationIgnored private let clock: () -> TimeInterval
    @ObservationIgnored private var lastTick: TimeInterval = 0
    @ObservationIgnored private var finishedAt: TimeInterval = 0
    @ObservationIgnored private var countdownEnds: TimeInterval = 0
    @ObservationIgnored private var countdownLength: Double = 0
    @ObservationIgnored private var target: Double = 0
    /// Current speed in words per second, eased so a change of pace never jerks the text.
    @ObservationIgnored private var rate: Double = 0

    init(baseWPM: Int = Speed.default,
         clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.baseWPM = Speed.clamp(baseWPM)
        self.clock = clock
    }

    /// Words per minute the clock pacer is heading for right now.
    var effectiveWPM: Double {
        guard phase == .running, !isPaused, !isScrubbing, !followsVoice else { return 0 }
        return Double(baseWPM) * (isHovering ? Speed.hoverFactor : 1)
    }

    /// Something on screen is moving or counting, so the display timer is needed.
    var needsTicks: Bool {
        switch phase {
        case .idle: return false
        case .countdown: return true
        case .running: return !isPaused && !isScrubbing
        case .finished: return !autoCloseHeld
        }
    }

    /// There is a place worth coming back to.
    var canResume: Bool { progress > 0.5 && progress < totalWeight - 0.5 && phase != .finished }

    var fraction: Double { totalWeight > 0 ? min(max(progress / totalWeight, 0), 1) : 0 }
    var secondsRemaining: Double { max(0, totalWeight - progress) * 60 / Double(baseWPM) }

    // MARK: Layout

    /// Replace the wrapped-line weights (font, width or text change). The place in words is kept unless a new one is given.
    func setLines(weights: [Double], position: Double? = nil) {
        settle()
        if let position, phase != .finished { progress = max(0, position) }
        lineWeights = weights
        totalWeight = weights.reduce(0, +)
        // Never "finish" because of an edit: stay just inside the last line instead.
        if phase != .finished { progress = min(progress, max(0, totalWeight - 1)) } else { progress = totalWeight }
        target = progress
        if followsVoice { rate = 0 }
    }

    /// Fractional line index of the reading position.
    var linePosition: Double {
        guard !lineWeights.isEmpty else { return 0 }
        var remaining = progress
        for (i, w) in lineWeights.enumerated() {
            if remaining < w { return Double(i) + remaining / w }
            remaining -= w
        }
        return Double(lineWeights.count)
    }

    /// Which line sits in the reading slot. Lines hold still while they are read and change over around the line break,
    /// so the eyes rest on steady text instead of chasing a crawl.
    var readingPosition: Double {
        let p = linePosition, last = Double(max(lineWeights.count - 1, 0)), window = 0.14
        if followsVoice {       // a line leaves only once all of its words were heard, and the text never waits between two lines
            let line = p.rounded(.down), i = Int(line)
            let left = lineWeights.indices.contains(i) ? (1 - (p - line)) * lineWeights[i] : 1
            let isRead = left < 0.5 && target >= progress + left - 1e-6
            return min(isRead ? line + 1 : line, last)
        }
        let boundary = p.rounded()
        guard boundary > 0, abs(p - boundary) < window else { return min(p.rounded(.down), last) }
        let t = (p - boundary + window) / (2 * window)
        return min(boundary - 1 + t * t * (3 - 2 * t), last)
    }

    /// Same as `linePosition`, but the last line never leaves the reading slot.
    var displayLinePosition: Double { min(linePosition, Double(max(lineWeights.count - 1, 0))) }

    // MARK: Transport

    /// Begin at `position` words, after `countdown` seconds.
    func start(at position: Double = 0, countdown seconds: Int = 0) {
        guard totalWeight > 0 else { return }
        progress = min(max(position, 0), max(0, totalWeight - 1))
        target = progress
        rate = 0
        isPaused = false
        isScrubbing = false
        autoCloseHeld = false
        closeRemaining = nil
        lastTick = clock()
        countdown = seconds
        countdownEnds = lastTick + Double(seconds)
        countdownLength = Double(seconds)
        phase = seconds > 0 ? .countdown : .running
    }

    /// How much of the countdown has passed, 0 to 1.
    var countdownFraction: Double { countdownLength > 0 ? min(max(1 - (countdownEnds - lastTick) / countdownLength, 0), 1) : 1 }

    func skipCountdown() {
        guard phase == .countdown else { return }
        countdown = 0
        lastTick = clock()
        phase = .running
    }

    /// Leave the screen but keep the place.
    func suspend() {
        settle()
        if phase == .finished { progress = 0 }
        phase = .idle
        isPaused = false
        isHovering = false
        isScrubbing = false
        autoCloseHeld = false
        closeRemaining = nil
        countdown = 0
        rate = 0
        target = progress
    }

    /// Set the place while off screen (choosing another script).
    func load(position: Double) {
        progress = min(max(position, 0), totalWeight)
        target = progress
        rate = 0
    }

    func togglePause() { setPaused(!isPaused) }

    func setPaused(_ paused: Bool) {
        if phase == .countdown, paused { skipCountdown() }
        guard phase == .running, paused != isPaused else { return }
        settle()
        isPaused = paused
        rate = 0
        lastTick = clock()
    }

    func setHovering(_ hovering: Bool) {
        guard hovering != isHovering else { return }
        settle()
        isHovering = hovering
    }

    func setBaseSpeed(_ wpm: Int) {
        settle()
        baseWPM = Speed.clamp(wpm)
    }

    func adjustSpeed(by delta: Int) { setBaseSpeed(baseWPM + delta) }

    // MARK: Moving by hand

    /// Go to a place in words. From the end screen this carries on reading.
    func seek(to words: Double) {
        guard totalWeight > 0, phase != .idle else { return }
        settle()
        skipCountdown()
        if phase == .finished { phase = .running; closeRemaining = nil; autoCloseHeld = false }
        progress = min(max(words, 0), max(0, totalWeight - 0.01))
        target = progress
        rate = 0        // or the glide towards the old place would carry on past the new one
    }

    /// Move by lines, landing on the start of a line. Going back from mid-line first returns to its start.
    func step(lines: Int) {
        guard lines != 0, !lineWeights.isEmpty else { return }
        let here = phase == .finished ? Double(lineWeights.count - 1) : displayLinePosition
        let current = Int(here), intoLine = here - Double(current)
        let goal = lines < 0 && intoLine > 0.35 ? current + lines + 1 : current + lines
        seek(to: start(ofLine: goal))
    }

    func setScrubbing(_ on: Bool) {
        guard on != isScrubbing else { return }
        settle()
        isScrubbing = on
        rate = 0
        lastTick = clock()
    }

    func start(ofLine line: Int) -> Double {
        lineWeights.prefix(min(max(line, 0), max(lineWeights.count - 1, 0))).reduce(0, +)
    }

    // MARK: Voice

    /// The reader has said everything before `words`; glide there.
    func follow(to words: Double) {
        guard followsVoice, phase == .running, !isPaused, !isScrubbing else { return }
        target = min(max(words, 0), totalWeight)
    }

    /// Where matching should look from: the place the text is heading for.
    var voicePosition: Double { target }

    // MARK: End of script

    /// Cancel the end-of-script auto-minimize and keep the overlay where it is.
    func holdOpen() {
        guard phase == .finished else { return }
        autoCloseHeld = true
        closeRemaining = nil
    }

    var autoCloseDue: Bool { phase == .finished && !autoCloseHeld && closeRemaining == 0 }

    // MARK: Time

    /// Advance to "now". Call from the display timer.
    func tick() { settle() }

    private func settle() {
        let now = clock()
        let dt = max(0, now - lastTick)
        lastTick = now
        switch phase {
        case .idle: return
        case .countdown:
            let left = countdownEnds - now
            if left <= 0 { countdown = 0; phase = .running } else if countdown != Int(left.rounded(.up)) { countdown = Int(left.rounded(.up)) }
        case .finished:
            if !autoCloseHeld { closeRemaining = max(0, Speed.autoCloseDelay - (now - finishedAt)) }
        case .running:
            guard !isPaused, !isScrubbing, dt > 0 else { return }
            if followsVoice { glide(dt) } else { progress += cruise(dt) }
            if progress >= totalWeight - 1e-6 { finish() }
        }
    }

    /// Distance covered in `dt` while easing (time constant 0.12 s) towards the wanted speed; exact for any step size.
    private func cruise(_ dt: Double) -> Double {
        let goal = effectiveWPM / 60, tau = 0.12
        let decay = exp(-dt / tau)
        let distance = goal * dt + (rate - goal) * tau * (1 - decay)
        rate = goal + (rate - goal) * decay
        return distance
    }

    /// Critically damped approach to the matched place: no overshoot, no motion without a match.
    private func glide(_ dt: Double) {
        let omega = 4.5     // recognised words arrive about once a second; this joins them into one movement
        let x = progress - target, decay = exp(-omega * dt)
        let k = rate + omega * x
        progress = max(0, target + (x + k * dt) * decay)
        rate = (rate - omega * k * dt) * decay
        if abs(progress - target) < 0.01 { progress = target; rate = 0 }
    }

    private func finish() {
        progress = totalWeight
        phase = .finished
        finishedAt = clock()
        closeRemaining = Speed.autoCloseDelay
    }
}
