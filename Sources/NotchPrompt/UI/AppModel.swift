import AppKit
import Combine

/// Shared state between the editor window, status menu and prompter panel.
@MainActor
final class AppModel: ObservableObject {
    @Published var script: String {
        didSet { if script != oldValue { scheduleSave() } }
    }
    @Published var fontSize: Double {
        didSet { prefs.fontSize = fontSize }
    }
    @Published var tipDismissed: Bool {
        didSet { prefs.tipDismissed = tipDismissed }
    }
    @Published var prompterVisible = false
    @Published var saveError: String?

    let engine: PrompterEngine
    let store: ScriptStore
    private let prefs: Preferences
    private var saveTask: Task<Void, Never>?
    private var bag = Set<AnyCancellable>()

    /// Set by the app delegate; toggles the notch panel.
    var togglePrompter: () -> Void = {}

    init(store: ScriptStore = ScriptStore(), prefs: Preferences = Preferences()) {
        self.store = store
        self.prefs = prefs
        script = store.load()
        fontSize = prefs.fontSize
        tipDismissed = prefs.tipDismissed
        engine = PrompterEngine(baseWPM: prefs.baseWPM)
        engine.$baseWPM.dropFirst().sink { [prefs] in prefs.baseWPM = $0 }.store(in: &bag)
    }

    var canStart: Bool { !script.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var wordCount: Int { TextLayout.wordCount(script) }
    var estimatedMinutes: Double { Double(wordCount) / Double(engine.baseWPM) }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        saveTask?.cancel()
        do { try store.save(script); saveError = nil }
        catch { saveError = "Couldn’t save script: \(error.localizedDescription)" }
    }
}
