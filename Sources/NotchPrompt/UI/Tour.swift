import AppKit
import Observation

/// The first run: the real prompter comes out and asks for one thing at a time, and moves on once it has been done.
/// It runs on a library and settings of its own, so it never touches the reader's scripts or their place in them.
@MainActor @Observable
final class Tour {
    enum Stage: Equatable { case opening, step(Int), ending }
    enum Ask { case pause, scroll, hide }
    static let asks: [Ask] = [.pause, .scroll, .hide]

    private(set) var stage = Stage.opening
    /// The step on screen has just been done; its praise shows for a moment.
    private(set) var isDone = false
    /// The welcome window is on screen, so shortcuts belong to the tour.
    private(set) var isOpen = false

    let model: AppModel
    @ObservationIgnored let controller: PrompterController
    @ObservationIgnored private var wasHidden = false
    @ObservationIgnored private var next: Task<Void, Never>?

    init(like own: AppModel) {
        let name = "CueRafterTour", defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? FileManager.default.removeItem(at: root)
        model = AppModel(library: ScriptLibrary(root: root), prefs: Preferences(defaults: defaults))
        model.countdown = 0
        model.voice = false         // a launch argument reaches every defaults suite, and the tour never listens
        model.display = own.display
        model.hotKeys = own.hotKeys
        model.addScript(name: L.appName)       // the prompter's header shows it on displays without a notch
        controller = PrompterController(model: model)
        controller.onAction = { [weak self] in
            if $0 == .pause, let engine = self?.model.engine, engine.phase == .running, engine.isPaused { self?.did(.pause) }
        }
        watch()
    }

    var keys: [String] { (model.hotKeys[.toggle] ?? HotKeyAction.toggle.defaultKey).symbols }

    // MARK: Moving through it

    func open(like own: AppModel) {
        guard !isOpen else { return }
        model.display = own.display
        use(own.hotKeys)
        stage = .opening
        isDone = false
        isOpen = true
    }

    /// The shortcuts can change in Settings while the tour is open.
    func use(_ hotKeys: [HotKeyAction: HotKey]) {
        guard model.hotKeys != hotKeys else { return }
        model.hotKeys = hotKeys
        if case .step(let n) = stage { model.text = says(n); model.saveNow() }
    }

    func close() {
        next?.cancel()
        isOpen = false
        controller.hide()
    }

    func begin() {
        guard stage == .opening else { return }
        go(to: .step(0))
    }

    func skipStep() {
        guard case .step(let n) = stage else { return }
        go(to: n + 1 < Self.asks.count ? .step(n + 1) : .ending)
    }

    /// A shortcut pressed while the tour is open.
    func perform(_ action: HotKeyAction) {
        if stage == .opening { if action == .toggle { begin() } } else { controller.perform(action, confirm: true) }
    }

    private func says(_ n: Int) -> String { L.tourSteps[n].says.replacingOccurrences(of: "{keys}", with: keys.joined()) }

    private func go(to stage: Stage) {
        next?.cancel()
        self.stage = stage
        isDone = false
        wasHidden = false
        switch stage {
        case .opening: return
        case .step(let n): model.text = says(n)
        case .ending: model.text = L.tourEndSays
        }
        model.saveNow()
        controller.startOver()
    }

    // MARK: Noticing what the reader does

    private func watch() {
        withObservationTracking {
            _ = (model.engine.isScrubbing, model.engine.autoCloseHeld, model.engine.phase, model.prompterVisible)
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.notice()
                self?.watch()
            }
        }
    }

    private func notice() {
        guard isOpen, !isDone, case .step = stage else { return }
        if model.engine.isScrubbing { did(.scroll) }
        if !model.prompterVisible { wasHidden = true } else if wasHidden { did(.hide) }
        if !isDone, repeats {
            after(0.6) { if $0.repeats { $0.controller.startOver() } }      // says it again until it is done
        }
    }

    private var repeats: Bool { model.engine.phase == .finished && !model.engine.autoCloseHeld }

    /// Pausing is reported by the controller, because the prompter also pauses by itself when the display goes to sleep.
    private func did(_ ask: Ask) {
        guard isOpen, !isDone, case .step(let n) = stage, Self.asks[n] == ask else { return }
        isDone = true
        after(1.4) { $0.skipStep() }
    }

    private func after(_ seconds: Double, _ act: @escaping @MainActor (Tour) -> Void) {
        next?.cancel()
        next = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if let self, !Task.isCancelled { act(self) }
        }
    }
}
