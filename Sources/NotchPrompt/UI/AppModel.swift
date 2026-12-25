import AppKit
import Observation

/// Shared state between the editor, Settings, the menus and the prompter.
@MainActor @Observable
final class AppModel {
    // MARK: Scripts
    private(set) var library: ScriptLibrary
    /// Text of the selected script.
    var text = "" { didSet { if text != oldValue, !isLoading { scheduleSave() } } }
    /// The selected script exists but can't be read, so it must not be edited or saved over.
    private(set) var isUnreadable = false
    /// The last deleted script, until the offer to undo goes away.
    private(set) var removed: ScriptLibrary.Removed?
    private(set) var problem: String?
    var hidesMigrationNotice = false

    // MARK: Prompter
    private(set) var wrapped = WrappedScript(lines: [], lineHeight: 28)
    var prompterVisible = false
    let engine: PrompterEngine
    let voiceFollower = VoiceFollower()

    // MARK: Preferences
    var fontSize: Double { didSet { prefs.fontSize = fontSize; layout() } }
    var width: Preferences.Width { didSet { prefs.width = width; layout() } }
    var lines: Int { didSet { prefs.lines = lines } }
    var opacity: Double { didSet { prefs.opacity = opacity } }
    var countdown: Int { didSet { prefs.countdown = countdown } }
    var display: String? { didSet { prefs.display = display } }
    var showOnLaunch: Bool { didSet { prefs.showOnLaunch = showOnLaunch } }
    var hotKeys: [HotKeyAction: HotKey] { didSet { prefs.hotKeys = hotKeys } }
    var voiceLocale: String? { didSet { prefs.voiceLocale = voiceLocale; if voice { prepareVoice() } } }
    var voice: Bool {
        didSet {
            prefs.voice = voice
            engine.followsVoice = voice
            if voice { prepareVoice() } else { voiceFollower.stop() }
        }
    }

    // MARK: Actions wired up by the app delegate
    @ObservationIgnored var togglePrompter: () -> Void = {}
    @ObservationIgnored var hidePrompter: () -> Void = {}
    @ObservationIgnored var showEditor: () -> Void = {}
    /// Shortcuts macOS wouldn't give us.
    var unavailableHotKeys: Set<HotKeyAction> = []
    @ObservationIgnored var checkHotKeys: () -> Void = {}
    @ObservationIgnored var suspendHotKeys: (Bool) -> Void = { _ in }

    @ObservationIgnored let prefs: Preferences
    @ObservationIgnored private var isLoading = false
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var undoTask: Task<Void, Never>?
    /// The text the engine's position refers to.
    @ObservationIgnored private var laidOutText = ""
    /// The text as last read from or written to disk; nil when a failed save leaves that uncertain.
    @ObservationIgnored private var savedText: String?
    @ObservationIgnored private var searchable: [UUID: (modified: Date, text: String)] = [:]

    init(library: ScriptLibrary = ScriptLibrary(), prefs: Preferences = Preferences()) {
        self.library = library
        self.prefs = prefs
        fontSize = prefs.fontSize
        width = prefs.width
        lines = prefs.lines
        opacity = prefs.opacity
        countdown = prefs.countdown
        display = prefs.display
        showOnLaunch = prefs.showOnLaunch
        hotKeys = prefs.hotKeys
        voiceLocale = prefs.voiceLocale
        voice = prefs.voice && VoiceFollower.isSupported
        engine = PrompterEngine(baseWPM: prefs.baseWPM)
        engine.followsVoice = voice
        load()
    }

    var selected: ScriptInfo? { library.scripts.first { $0.id == library.selected } }
    var canStart: Bool { !isUnreadable && !text.allSatisfy(\.isWhitespace) }
    var words: Int { TextLayout.wordCount(text) }

    // MARK: Pace

    func setSpeed(_ wpm: Int) {
        engine.setBaseSpeed(wpm)
        prefs.baseWPM = engine.baseWPM
    }
    func adjustSpeed(by delta: Int) { setSpeed(engine.baseWPM + delta) }

    /// How long the script takes at the chosen speed.
    var length: TimeInterval { engine.totalWeight * 60 / Double(engine.baseWPM) }
    func setLength(_ seconds: TimeInterval) {
        guard seconds > 0 else { return }
        setSpeed(Int((engine.totalWeight * 60 / seconds).rounded()))
    }

    /// Fifteen seconds longer or shorter, landing on a quarter minute. One word a minute at least: on an hour-long script that is more than 15 seconds.
    func stepLength(longer: Bool) {
        let before = engine.baseWPM
        setLength(max(1, longer ? ((length + 2) / 15).rounded(.down) * 15 + 15 : ((length - 2) / 15).rounded(.up) * 15 - 15))
        if engine.baseWPM == before { setSpeed(before + (longer ? -1 : 1)) }
    }

    private func prepareVoice() { voiceFollower.prepare(locale: voiceLocale) }

    // MARK: Library

    /// True when that script is now the open one.
    @discardableResult
    func select(_ id: UUID?) -> Bool {
        if id == library.selected { return true }
        guard leaveScript(), attempt({ try library.select(id) }) else { return false }
        load()
        return true
    }

    @discardableResult
    func addScript(text: String = "", name: String? = nil) -> Bool {
        guard leaveScript(), attempt({ try library.add(text: text, name: name) }) else { return false }
        load()
        return true
    }

    func duplicate(_ id: UUID) {
        guard saveNow(), let info = library.scripts.first(where: { $0.id == id }) else { return }
        guard let copy = try? library.text(id) else { problem = L.unreadable; return }
        addScript(text: copy, name: L.copyName(info.title))
    }

    func rename(_ name: String) {
        guard let id = library.selected else { return }
        attempt { try library.rename(id, to: name) }
    }

    func delete(_ id: UUID) {
        let isOpen = id == library.selected
        if isOpen, !leaveScript() { return }        // Undo brings back what is on disk, so that has to be up to date
        guard attempt({ removed = try library.remove(id) }) else { return }
        searchable[id] = nil
        if isOpen { load() }        // deleting another script leaves this one, and unsaved typing in it, alone
        undoTask?.cancel()
        undoTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled { self?.removed = nil }
        }
    }

    func undoDelete() {
        guard let r = removed, leaveScript(), attempt({ try library.restore(r) }) else { return }
        removed = nil
        load()
    }

    /// Text and Markdown files, picked or dropped. The originals are only read.
    func importFiles(_ urls: [URL]) {
        var failed: [String] = []
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            var used = String.Encoding.utf8
            guard ["txt", "md", "markdown", "text"].contains(url.pathExtension.lowercased()),
                  let content = (try? String(contentsOf: url, encoding: .utf8)) ?? (try? String(contentsOf: url, usedEncoding: &used)) else {
                failed.append(url.lastPathComponent)
                continue
            }
            if !addScript(text: content.replacingOccurrences(of: "\r\n", with: "\n"), name: url.deletingPathExtension().lastPathComponent) { failed.append(url.lastPathComponent) }
        }
        if !failed.isEmpty, savedText != nil {       // unsaved typing matters more than a file that didn't come in
            problem = L.importFailed(failed.joined(separator: "”, “"))
        }
    }

    /// Search looks at titles and contents. Each file is read once per change.
    func matches(_ script: ScriptInfo, _ search: String) -> Bool {
        if script.title.localizedStandardContains(search) { return true }
        if searchable[script.id]?.modified != script.modified {
            searchable[script.id] = (script.modified, (try? library.text(script.id)) ?? "")
        }
        return searchable[script.id]?.text.localizedStandardContains(search) == true
    }

    /// False when the text couldn't be saved; then this script stays open rather than losing what was typed.
    private func leaveScript() -> Bool {
        hidePrompter()
        return saveNow()
    }

    private func load() {
        isLoading = true
        defer { isLoading = false }
        isUnreadable = false
        do { text = try library.selected.map(library.text) ?? "" } catch { text = ""; isUnreadable = true }
        laidOutText = text
        savedText = text
        layout()
        engine.load(position: selected?.position ?? 0)
    }

    // MARK: Saving

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            if !Task.isCancelled { self?.saveNow() }
        }
    }

    /// True when everything typed, and the place in the script, is on disk.
    @discardableResult
    func saveNow() -> Bool {
        saveTask?.cancel()
        guard !isUnreadable else { return true }
        if text != laidOutText { layout() }
        if text != savedText {
            savedText = nil
            guard attempt({
                if let id = library.selected { try library.save(text, for: id) } else { try library.add(text: text) }
            }) else { return false }
            savedText = text
        }
        guard let id = library.selected else { return true }
        return attempt { try library.setPosition(engine.progress, for: id) }
    }

    @discardableResult
    private func attempt(_ work: () throws -> Void) -> Bool {
        do { try work(); problem = nil; return true } catch { problem = L.saveFailed(error.localizedDescription); return false }
    }

    func dismissProblem() { problem = nil }

    // MARK: Layout

    /// Wraps the script for the prompter and keeps the reader on the same word.
    func layout() {
        let place = TextLayout.carry(engine.progress, from: laidOutText, to: text)
        laidOutText = text
        wrapped = TextLayout.wrap(text, fontSize: fontSize, width: PrompterMetrics.textWidth(width.points))
        engine.setLines(weights: wrapped.lines.map(\.weight), position: place)
    }
}
