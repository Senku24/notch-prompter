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
    /// The tour's prompter is about to take the place of the reader's own.
    @ObservationIgnored var onBegin: () -> Void = {}
    @ObservationIgnored private var wasHidden = false
    @ObservationIgnored private var next: Task<Void, Never>?

    init(like own: AppModel) {
        let name = "CueRafterTour", defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? FileManager.default.removeItem(at: root)
        model = AppModel(library: ScriptLibrary(root: root), prefs: Preferences(defaults: defaults))
        model.countdown = 0
        model.display = own.display
        model.hotKeys = own.hotKeys
        model.addScript(name: L.appName)       // the prompter's header shows it on displays without a notch
        controller = PrompterController(model: model)
        watch()
    }

    var keys: [String] { (model.hotKeys[.toggle] ?? HotKeyAction.toggle.defaultKey).symbols }

    // MARK: Moving through it

    func open(like own: AppModel) {
        guard !isOpen else { return }
        model.display = own.display
        model.hotKeys = own.hotKeys
        stage = .opening
        isDone = false
        isOpen = true
    }

    func close() {
        next?.cancel()
        isOpen = false
        controller.hide()
    }

    func begin() {
        guard stage == .opening else { return }
        onBegin()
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

    private func go(to stage: Stage) {
        next?.cancel()
        self.stage = stage
        isDone = false
        wasHidden = false
        switch stage {
        case .opening: return
        case .step(let n): model.text = L.tourSteps[n].says.replacingOccurrences(of: "{keys}", with: keys.joined())
        case .ending: model.text = L.tourEndSays
        }
        model.saveNow()
        controller.startOver()
    }

    // MARK: Noticing what the reader does

    private func watch() {
        withObservationTracking {
            _ = (model.engine.isPaused, model.engine.isScrubbing, model.engine.phase, model.prompterVisible)
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.notice()
                self?.watch()
            }
        }
    }

    private func notice() {
        guard isOpen, !isDone, case .step(let n) = stage else { return }
        let engine = model.engine
        if !model.prompterVisible { wasHidden = true }
        let did = switch Self.asks[n] {
        case .pause: engine.isPaused
        case .scroll: engine.isScrubbing
        case .hide: wasHidden && model.prompterVisible
        }
        if did {
            isDone = true
            after(1.4) { $0.skipStep() }
        } else if engine.phase == .finished {
            after(0.6) { if $0.model.engine.phase == .finished { $0.controller.startOver() } }      // says it again until it is done
        }
    }

    private func after(_ seconds: Double, _ act: @escaping @MainActor (Tour) -> Void) {
        next?.cancel()
        next = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if let self, !Task.isCancelled { act(self) }
        }
    }
}
