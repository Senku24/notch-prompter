import Foundation

/// A script's place in the library. The text itself lives in its own file.
struct ScriptInfo: Codable, Identifiable, Equatable, Hashable {
    var id = UUID()
    /// Name the user typed; nil means "use the first line".
    var name: String?
    var firstLine = ""
    var words = 0
    /// Words plus a pause for every blank line: what the length is worked out from.
    var beats = 0
    /// Reading position, in words, so a script can be resumed after a relaunch.
    var position: Double = 0
    var modified = Date()

    var title: String { name ?? (firstLine.isEmpty ? L.untitled : firstLine) }
}

/// Every script as a plain UTF-8 file plus one JSON index, written atomically in Application Support.
struct ScriptLibrary {
    private struct Index: Codable { var version = 1; var scripts: [ScriptInfo]; var selected: UUID?; var needsMigration: Bool? }

    let root: URL
    private(set) var scripts: [ScriptInfo] = []
    var selected: UUID?
    /// The script from version 1 is there but couldn't be copied in yet; every launch tries again.
    private(set) var needsMigration = false

    private var indexURL: URL { root.appendingPathComponent("library.json") }
    private var folder: URL { root.appendingPathComponent("Scripts", isDirectory: true) }
    private func url(_ id: UUID) -> URL { folder.appendingPathComponent("\(id.uuidString).txt") }

    init(root: URL? = nil) {
        self.root = root ?? FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("NotchPrompt", isDirectory: true)
        load()
    }

    private mutating func load() {
        if let data = try? Data(contentsOf: indexURL), let index = try? JSONDecoder().decode(Index.self, from: data) {
            scripts = index.scripts
            selected = index.selected
            if index.needsMigration == true { migrateV1() }
        } else if FileManager.default.fileExists(atPath: indexURL.path) {
            // Unreadable index: keep it for inspection and rebuild from the script files, so no text is ever lost.
            try? FileManager.default.moveItem(at: indexURL, to: root.appendingPathComponent("library-damaged-\(UUID().uuidString).json"))
        } else {
            migrateV1()
        }
        adoptOrphans()
        if selected == nil || !scripts.contains(where: { $0.id == selected }) { selected = scripts.first?.id }
    }

    /// V1 kept one script in script.txt. Copy it in; the original file stays where it was.
    private mutating func migrateV1() {
        let file = root.appendingPathComponent("script.txt"), open = selected
        guard FileManager.default.fileExists(atPath: file.path) else { return needsMigration = false }
        do {
            let old = try String(contentsOf: file, encoding: .utf8)
            needsMigration = false
            guard !old.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
            try add(text: old)
            if let open { selected = open }         // a late arrival doesn't push the open script aside
        } catch { needsMigration = true }
    }

    /// Script files the index doesn't know about (damaged index, interrupted save) come back into the list.
    private mutating func adoptOrphans() {
        let known = Set(scripts.map(\.id))
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        var found: [ScriptInfo] = []
        for f in files where f.pathExtension == "txt" {
            guard let id = UUID(uuidString: f.deletingPathExtension().lastPathComponent), !known.contains(id),
                  let text = try? String(contentsOf: f, encoding: .utf8) else { continue }
            var info = ScriptInfo(id: id)
            Self.describe(&info, text)
            info.modified = (try? f.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
            found.append(info)
        }
        guard !found.isEmpty else { return }
        scripts += found.sorted { $0.modified > $1.modified }
        try? saveIndex()
    }

    /// Throws rather than returning "": an unreadable file must never be mistaken for an empty script and saved over.
    func text(_ id: UUID) throws -> String { try String(contentsOf: url(id), encoding: .utf8) }

    @discardableResult
    mutating func add(text: String = "", name: String? = nil) throws -> UUID {
        var info = ScriptInfo(name: name)
        Self.describe(&info, text)
        try write(text, info.id)
        do { try commit { $0.scripts.insert(info, at: 0); $0.selected = info.id } } catch {
            try? FileManager.default.removeItem(at: url(info.id))       // or it would come back as an orphan
            throw error
        }
        return info.id
    }

    mutating func save(_ text: String, for id: UUID) throws {
        guard let i = scripts.firstIndex(where: { $0.id == id }) else { return }
        try write(text, id)
        try commit { Self.describe(&$0.scripts[i], text); $0.scripts[i].modified = Date() }
    }

    mutating func rename(_ id: UUID, to name: String) throws {
        guard let i = scripts.firstIndex(where: { $0.id == id }) else { return }
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        try commit { $0.scripts[i].name = n.isEmpty ? nil : n }
    }

    mutating func setPosition(_ words: Double, for id: UUID) throws {
        guard let i = scripts.firstIndex(where: { $0.id == id }), scripts[i].position != words else { return }
        try commit { $0.scripts[i].position = words }
    }

    struct Removed { var info: ScriptInfo; var text: String; var index: Int }

    /// A script that can't be read leaves the list too, but its file stays on disk and there is nothing to undo.
    mutating func remove(_ id: UUID) throws -> Removed? {
        guard let i = scripts.firstIndex(where: { $0.id == id }) else { return nil }
        let removed = (try? text(id)).map { Removed(info: scripts[i], text: $0, index: i) }, before = self
        try commit {
            $0.scripts.remove(at: i)
            if $0.selected == id { $0.selected = $0.scripts.isEmpty ? nil : $0.scripts[min(i, $0.scripts.count - 1)].id }
        }
        if removed != nil {
            do { try FileManager.default.removeItem(at: url(id)) } catch {
                self = before               // a file left behind would bring the script back at the next launch
                try? saveIndex()
                throw error
            }
        }
        return removed
    }

    mutating func restore(_ r: Removed) throws {
        try write(r.text, r.info.id)
        try commit { $0.scripts.insert(r.info, at: min(r.index, $0.scripts.count)); $0.selected = r.info.id }
    }

    mutating func select(_ id: UUID?) throws { try commit { $0.selected = id } }

    // MARK: Files

    /// The list in memory changes only once the new one is on disk.
    private mutating func commit(_ change: (inout ScriptLibrary) -> Void) throws {
        var next = self
        change(&next)
        try next.saveIndex()
        self = next
    }

    private func write(_ text: String, _ id: UUID) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url(id), options: .atomic)
    }

    private func saveIndex() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try JSONEncoder().encode(Index(scripts: scripts, selected: selected, needsMigration: needsMigration ? true : nil)).write(to: indexURL, options: .atomic)
    }

    private static func describe(_ info: inout ScriptInfo, _ text: String) {
        let line = text.split(whereSeparator: \.isNewline).first { !$0.allSatisfy(\.isWhitespace) } ?? ""
        info.firstLine = String(line.trimmingCharacters(in: CharacterSet(charactersIn: "# ").union(.whitespaces)).prefix(60))
        info.words = TextLayout.wordCount(text)
        info.beats = TextLayout.beats(text).count
    }
}
