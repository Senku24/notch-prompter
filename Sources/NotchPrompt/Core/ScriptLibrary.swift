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
    private struct Index: Codable { var version = 1; var scripts: [ScriptInfo]; var selected: UUID? }

    let root: URL
    private(set) var scripts: [ScriptInfo] = []
    var selected: UUID?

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
        guard let old = try? String(contentsOf: root.appendingPathComponent("script.txt"), encoding: .utf8),
              !old.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        _ = try? add(text: old)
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
        scripts.insert(info, at: 0)
        selected = info.id
        try saveIndex()
        return info.id
    }

    mutating func save(_ text: String, for id: UUID) throws {
        guard let i = scripts.firstIndex(where: { $0.id == id }) else { return }
        try write(text, id)
        Self.describe(&scripts[i], text)
        scripts[i].modified = Date()
        try saveIndex()
    }

    mutating func rename(_ id: UUID, to name: String) throws {
        guard let i = scripts.firstIndex(where: { $0.id == id }) else { return }
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        scripts[i].name = n.isEmpty ? nil : n
        try saveIndex()
    }

    mutating func setPosition(_ words: Double, for id: UUID) throws {
        guard let i = scripts.firstIndex(where: { $0.id == id }), scripts[i].position != words else { return }
        scripts[i].position = words
        try saveIndex()
    }

    struct Removed { var info: ScriptInfo; var text: String; var index: Int }

    mutating func remove(_ id: UUID) throws -> Removed? {
        guard let i = scripts.firstIndex(where: { $0.id == id }) else { return nil }
        let removed = Removed(info: scripts[i], text: try text(id), index: i)
        scripts.remove(at: i)
        if selected == id { selected = scripts.isEmpty ? nil : scripts[min(i, scripts.count - 1)].id }
        try saveIndex()
        try? FileManager.default.removeItem(at: url(id))
        return removed
    }

    mutating func restore(_ r: Removed) throws {
        try write(r.text, r.info.id)
        scripts.insert(r.info, at: min(r.index, scripts.count))
        selected = r.info.id
        try saveIndex()
    }

    mutating func select(_ id: UUID?) { selected = id; try? saveIndex() }

    // MARK: Files

    private func write(_ text: String, _ id: UUID) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url(id), options: .atomic)
    }

    private func saveIndex() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try JSONEncoder().encode(Index(scripts: scripts, selected: selected)).write(to: indexURL, options: .atomic)
    }

    private static func describe(_ info: inout ScriptInfo, _ text: String) {
        let line = text.split(whereSeparator: \.isNewline).first { !$0.allSatisfy(\.isWhitespace) } ?? ""
        info.firstLine = String(line.trimmingCharacters(in: CharacterSet(charactersIn: "# ").union(.whitespaces)).prefix(60))
        info.words = TextLayout.wordCount(text)
        info.beats = TextLayout.beats(text).count
    }
}
