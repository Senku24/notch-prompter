import AppKit
import Observation
import SwiftUI

/// Owns the overlay: placement, coming out of and going back into the notch, the display timer, scrolling and voice.
@MainActor
final class PrompterController {
    private let model: AppModel
    private let state: PrompterState
    private var engine: PrompterEngine { model.engine }
    private var panel: PrompterPanel?
    private var host: PrompterHostingView<PrompterView>?
    private var link: CADisplayLink?
    private var lastFrame: TimeInterval = 0
    private var observers: [NSObjectProtocol] = []
    /// Bumped on every show and hide so a finished animation can't act on a newer one.
    private var generation = 0

    private var scrubPosition: Double?
    private var scrubEnd: Task<Void, Never>?
    private var flashEnd: Task<Void, Never>?
    private var matcher = ScriptMatcher(lines: [])
    private var isListening = false
    private var listeningLocale: String?
    /// The phase the last frame saw. It can also change between frames: a hover or a shortcut brings the engine up to date too.
    private var lastPhase = PrompterEngine.Phase.idle

    /// The overlay came on screen or left it.
    var onVisibility: () -> Void = {}
    var onEdit: () -> Void = {}
    /// The reader used one of the controls, a shortcut or a click.
    var onAction: (HotKeyAction) -> Void = { _ in }

    init(model: AppModel) {
        self.model = model
        state = PrompterState(geometry: Self.geometry(for: Self.screen(model.display)))
        let center = NotificationCenter.default, workspace = NSWorkspace.shared.notificationCenter
        observers = [
            center.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.place() } },
            workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.place() } },
            workspace.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.state.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion } }
        ]
        // Nobody can read a dark screen: hold the place and let go of the microphone until the reader resumes.
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            observers.append(workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.pauseForSleep() } })
        }
        model.voiceFollower.onHeard = { [weak self] in self?.heard($0) ?? false }
        watchModel()
    }

    /// Changes made in the editor or Settings show up straight away.
    private func watchModel() {
        withObservationTracking {
            _ = (model.wrapped, model.width, model.lines, model.display, model.voice, model.voiceLocale)
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                if self.model.prompterVisible { self.adoptLayout(); self.place(); self.wake() }
                self.watchModel()
            }
        }
    }

    // MARK: Placement

    /// The chosen display, otherwise the one with a notch, otherwise the main one.
    static func screen(_ id: String?) -> NSScreen? {
        NSScreen.screens.first { id != nil && $0.uuid == id } ?? NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.screens.first
    }

    static func geometry(for s: NSScreen?) -> NotchGeometry {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "fakeNotch"), let f = s?.frame {
            return NotchGeometry(screenFrame: f, visibleFrame: f, safeAreaTop: 32,
                                 auxiliaryTopLeft: CGRect(x: f.minX, y: f.maxY - 32, width: f.width / 2 - 92, height: 32),
                                 auxiliaryTopRight: CGRect(x: f.midX + 92, y: f.maxY - 32, width: f.width / 2 - 92, height: 32))
        }
        #endif
        return NotchGeometry(screenFrame: s?.frame ?? CGRect(x: 0, y: 0, width: 1440, height: 900),
                      visibleFrame: s?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 875),
                      safeAreaTop: s?.safeAreaInsets.top ?? 0,
                      auxiliaryTopLeft: s?.auxiliaryTopLeftArea, auxiliaryTopRight: s?.auxiliaryTopRightArea)
    }

    private var bodyHeight: CGFloat { PrompterMetrics.bodyHeight(lines: model.lines, lineHeight: state.wrapped.lineHeight) }

    /// The window has a fixed size; only the shell inside it moves.
    private func place() {
        state.geometry = Self.geometry(for: Self.screen(model.display))
        let m = PrompterMetrics.margin
        panel?.setFrame(state.geometry.frame(width: model.width.points + 2 * m.width, bodyHeight: bodyHeight + m.height), display: true)
    }

    private func adoptLayout() {
        guard state.wrapped != model.wrapped else { return }
        state.wrapped = model.wrapped
        matcher = ScriptMatcher(lines: model.wrapped.lines)
        state.position = min(state.position, Double(max(state.wrapped.lines.count - 1, 0)))
    }

    // MARK: Show and hide

    func toggle() { model.prompterVisible ? hide() : show() }

    /// Comes out of the notch at the place where reading stopped.
    func show(fromStart: Bool = false) {
        guard model.canStart, !model.prompterVisible else { return }
        model.saveNow()
        engine.followsVoice = model.voice
        state.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        adoptLayout()
        let start = engine.canResume && !fromStart ? engine.progress : 0
        engine.load(position: start)
        state.position = engine.readingPosition.rounded(.down)
        showProgress()
        state.edge = 0
        state.edgeOpacity = 0

        let panel = panel ?? makePanel()
        place()
        panel.layoutIfNeeded()          // settle the layout first, or it would be animated along with the shell
        panel.orderFrontRegardless()
        model.prompterVisible = true
        onVisibility()
        generation += 1
        let mine = generation, countdown = model.countdown

        // One turn of the run loop, so the tucked-in shell is on screen before it opens.
        DispatchQueue.main.async { [self] in
            guard mine == generation else { return }
            withAnimation(state.reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.42, dampingFraction: 0.84)) { state.isOpen = true }
            withAnimation(.easeOut(duration: 0.22).delay(state.reduceMotion ? 0 : 0.12)) { state.showsContent = true }
            begin(at: start, countdown: countdown)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [self] in if mine == generation { checkPointer() } }
        }
    }

    private func begin(at position: Double, countdown: Int) {
        engine.start(at: position, countdown: countdown)
        if countdown > 0 { state.edge = 0; state.edgeOpacity = 1 }
        wake()
    }

    /// Tucks back into the notch. The place in the script is kept.
    func hide() {
        guard model.prompterVisible, let panel else { return }
        generation += 1
        let mine = generation
        endScrub()
        engine.suspend()
        syncVoice()
        if model.voiceFollower.state == .nothingToRead { model.voiceFollower.stop() }       // the next script may be fine
        link?.isPaused = true
        model.prompterVisible = false
        model.saveNow()
        state.isHovering = false
        state.flash = nil
        withAnimation(.easeOut(duration: 0.12)) { state.showsContent = false; state.edgeOpacity = 0 }
        withAnimation(state.reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.3)) { state.isOpen = false } completion: { [weak self] in
            guard let self, mine == self.generation else { return }
            panel.orderOut(nil)
            state.wrapped.lines = []        // a deleted script must not live on here; showing takes the text from the model again
            matcher = ScriptMatcher(lines: [])
        }
        onVisibility()
    }

    private func makePanel() -> PrompterPanel {
        let actions = PrompterActions(
            edit: { [weak self] in self?.hide(); self?.onEdit() },
            minimize: { [weak self] in self?.hide() },
            tapText: { [weak self] in self?.tapText() },
            togglePause: { [weak self] in self?.perform(.pause) },
            slower: { [weak self] in self?.model.adjustSpeed(by: -Speed.step) },
            faster: { [weak self] in self?.model.adjustSpeed(by: Speed.step) },
            back: { [weak self] in self?.perform(.back) },
            forward: { [weak self] in self?.perform(.forward) },
            startOver: { [weak self] in self?.startOver() },
            keepOpen: { [weak self] in self?.keepOpen() },
            useTimer: { [weak self] in self?.useTimer() })
        let host = PrompterHostingView(rootView: PrompterView(model: model, state: state, actions: actions))
        host.sizingOptions = []
        host.onPointer = { [weak self] in self?.pointerMoved($0) }
        host.onScroll = { [weak self] in self?.scrolled($0) }
        let panel = PrompterPanel()
        panel.contentView = host
        let link = host.displayLink(target: self, selector: #selector(frame(_:)))
        link.isPaused = true
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.host = host
        self.link = link
        self.panel = panel
        return panel
    }

    // MARK: Actions

    /// A shortcut, a menu command or one of the overlay's own buttons.
    func perform(_ action: HotKeyAction, confirm: Bool = false) {
        if action == .toggle { return toggle() }
        guard model.prompterVisible else { return }
        switch action {
        case .toggle: break
        case .slower where engine.followsVoice, .faster where engine.followsVoice: return      // the voice sets the pace
        case .pause: if engine.phase == .finished { keepOpen() } else { engine.togglePause() }
        case .slower: model.adjustSpeed(by: -Speed.step)
        case .faster: model.adjustSpeed(by: Speed.step)
        case .back: endScrub(); engine.step(lines: -1); reanchorVoice()
        case .forward: endScrub(); engine.step(lines: 1); reanchorVoice()
        }
        onAction(action)
        if confirm, action == .slower || action == .faster { flash(L.wpm(engine.baseWPM)) }
        wake()
    }

    private func tapText() {
        if engine.phase == .countdown { engine.skipCountdown(); endEdge(); wake() } else if engine.phase == .running { perform(.pause) }
    }

    /// Read on at the set speed, for this session.
    func useTimer() { engine.followsVoice = false; wake() }

    private func pauseForSleep() {
        guard model.prompterVisible else { return }
        engine.setPaused(true)
        endEdge()
        wake()
    }

    func startOver() {
        guard model.prompterVisible else { return show(fromStart: true) }
        endScrub()
        engine.start()
        reanchorVoice()
        endEdge()
        wake()
    }

    private func keepOpen() { engine.holdOpen(); endEdge(); wake() }

    private func endEdge() { withAnimation(.easeOut(duration: 0.2)) { state.edgeOpacity = 0 } }

    private func flash(_ text: String) {
        state.flash = text
        flashEnd?.cancel()
        flashEnd = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            if !Task.isCancelled { self?.state.flash = nil }
        }
    }

    // MARK: Pointer and scrolling

    /// The window is larger than the shell; its clear margins belong to whatever is underneath.
    private func isInsideShell(_ point: CGPoint) -> Bool {
        let grow = state.isHovering && !state.reduceMotion ? PrompterMetrics.hoverGrow : .zero
        let size = CGSize(width: model.width.points + grow.width, height: state.geometry.headerHeight + bodyHeight + grow.height)
        return CGRect(x: ((panel?.frame.width ?? 0) - size.width) / 2, y: 0, width: size.width, height: size.height).contains(point)
    }

    private func pointerMoved(_ point: CGPoint?) {
        guard model.prompterVisible, state.isOpen else { return }
        let inside = point.map(isInsideShell) ?? false
        guard inside != state.isHovering else { return }
        withAnimation(state.reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.9)) { state.isHovering = inside }
        engine.setHovering(inside)
    }

    #if DEBUG
    func debugHover(_ on: Bool) { withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { state.isHovering = on }; engine.setHovering(on) }
    #endif

    private func checkPointer() {
        guard let panel, let host else { return }
        let p = host.convert(panel.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil)
        pointerMoved(host.bounds.contains(p) ? p : nil)
    }

    /// Two fingers move the text one to one; reading picks up from the nearest line shortly after.
    private func scrolled(_ event: NSEvent) {
        guard model.prompterVisible, engine.phase != .idle, event.scrollingDeltaY != 0,
              let host, isInsideShell(host.convert(event.locationInWindow, from: nil)) else { return }
        let last = Double(max(state.wrapped.lines.count - 1, 0))
        let delta = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY / state.wrapped.lineHeight : (event.scrollingDeltaY > 0 ? 1 : -1)
        let p = min(max((scrubPosition ?? state.position) - delta, 0), last)
        scrubPosition = p
        engine.seek(to: engine.start(ofLine: Int(p.rounded())))
        engine.setScrubbing(true)
        endEdge()
        scrubEnd?.cancel()
        scrubEnd = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.6))
            if !Task.isCancelled { self?.endScrub(); self?.wake() }
        }
        wake()
    }

    private func endScrub() {
        scrubEnd?.cancel()
        guard scrubPosition != nil else { return }
        scrubPosition = nil
        engine.setScrubbing(false)
        reanchorVoice()
    }

    // MARK: Voice

    private func heard(_ words: [String]) -> Bool {
        let cursor = matcher.cursor(at: engine.voicePosition)
        guard let next = matcher.advance(from: cursor, heard: words) else { return false }
        engine.follow(to: matcher.progress(of: next, total: engine.totalWeight))
        wake()
        return true
    }

    private func reanchorVoice() {
        if isListening { model.voiceFollower.forget() }
    }

    /// The microphone is on only while the script can move.
    private func syncVoice() {
        let wanted = engine.followsVoice && (engine.phase == .countdown || engine.phase == .running && !engine.isPaused)
        if wanted, matcher.words.isEmpty {
            isListening = false
            if model.voiceFollower.state != .nothingToRead { model.voiceFollower.refuseEmptyScript() }
            return
        }
        guard wanted != isListening || wanted && listeningLocale != model.voiceLocale else { return }
        isListening = wanted
        listeningLocale = model.voiceLocale
        if wanted { model.voiceFollower.start(locale: model.voiceLocale, hints: matcher.hints) } else { model.voiceFollower.stop() }
    }

    // MARK: Frames

    private func wake() {
        syncVoice()
        guard let link, link.isPaused else { return }
        lastFrame = 0
        link.isPaused = false
    }

    /// Handed to the view in visible steps, so holding a line still costs next to nothing.
    private func showProgress() {
        let f = (engine.fraction * 600).rounded() / 600, left = Int(engine.secondsRemaining.rounded(.up))
        if state.fraction != f { state.fraction = f }
        if state.secondsLeft != left { state.secondsLeft = left }
        let closing = Int((engine.closeRemaining ?? 0).rounded(.up))
        if state.closesIn != closing { state.closesIn = closing }
        guard engine.followsVoice else { return }
        let p = engine.linePosition, line = Int(p), spoken = state.wrapped.lines.indices.contains(line) ? Int((p - Double(line)) * state.wrapped.lines[line].weight + 0.5) : 0
        if state.spokenLine != line { state.spokenLine = line }
        if state.spokenWords != spoken { state.spokenWords = spoken }
    }

    @objc private func frame(_ link: CADisplayLink) {
        let dt = lastFrame > 0 ? link.timestamp - lastFrame : 1 / 60
        lastFrame = link.timestamp
        engine.tick()
        if engine.phase != lastPhase {
            lastPhase = engine.phase
            syncVoice()
            if lastPhase == .running { endEdge() }
        }
        if engine.phase == .countdown { state.edge = engine.countdownFraction }
        if engine.autoCloseDue { return hide() }
        if engine.phase == .finished, let left = engine.closeRemaining {
            state.edgeOpacity = 1
            state.edge = left / Speed.autoCloseDelay
        }

        showProgress()

        // Everything that moves the text (reading, stepping, letting go of a scroll) eases into place the same way.
        // Paused text rests on a whole line, even when the pause fell between two.
        let goal = scrubPosition ?? (engine.isPaused ? engine.readingPosition.rounded() : engine.readingPosition)
        let gap = goal - state.position
        if state.reduceMotion {
            let line = goal.rounded(.down)
            if line != state.position { state.position = line }
        } else if abs(gap) < 0.002 {
            if gap != 0 { state.position = goal }
        } else {
            state.position = scrubPosition != nil ? goal : state.position + gap * (1 - exp(-dt / (engine.followsVoice ? 0.09 : 0.06)))
        }
        if !engine.needsTicks, state.reduceMotion || state.position == goal { link.isPaused = true }
    }
}

extension NSScreen {
    /// Stays the same when displays are unplugged and rearranged.
    var uuid: String? {
        guard let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let id = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue() else { return nil }
        return CFUUIDCreateString(nil, id) as String
    }
}
