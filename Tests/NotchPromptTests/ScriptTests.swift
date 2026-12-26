import XCTest
@testable import NotchPrompt

final class ScriptTests: XCTestCase {
    // MARK: Following a voice

    private let lines = ["Thanks for joining today", "I want to show you how the new", "dashboard works and what comes next", "", "Then we will talk about reports"]
        .map { WrappedLine(text: $0, words: TextLayout.wordCount($0)) }

    func testMatcherPlacesTheReader() {
        let m = ScriptMatcher(lines: lines)
        let cases: [(name: String, from: Int, heard: String, to: Int?)] = [
            ("reads along", 0, "thanks for joining", 3),
            ("mishears one word", 0, "thanks for joining two day I want", 6),
            ("noise and side remarks", 5, "sorry my dog is barking", nil),
            ("silence", 5, "", nil),
            ("repeats an earlier line", 11, "thanks for joining today", nil),
            ("half a word", 12, "you how the new dash", 13),
            ("skips ahead", 0, "then we will talk about reports", 24)]
        for c in cases { XCTAssertEqual(m.advance(from: c.from, heard: ScriptMatcher.tokens(c.heard)), c.to, c.name) }
        let repeats = ScriptMatcher(lines: [WrappedLine(text: "how you see it and how it works", words: 8)])
        XCTAssertNil(repeats.advance(from: 5, heard: ["how", "you", "see", "it"]), "late words from just behind")
        let again = ScriptMatcher(lines: [WrappedLine(text: "Try again. Then try again.", words: 5)])
        XCTAssertNil(again.advance(from: 2, heard: ["try", "again"]), "words just read that also come further on")
        XCTAssertEqual(again.advance(from: 3, heard: ["try", "again"]), 5, "a new session after a pause, two words at once")
        XCTAssertEqual(again.advance(from: 3, heard: ["try", "again", "then", "try", "again"]), 5)
        XCTAssertEqual(again.advance(from: 3, heard: ["try"]), 4, "a new session after a pause")
        XCTAssertEqual(again.advance(from: 4, heard: ["try", "again"]), 5)
        let almost = ScriptMatcher(lines: [WrappedLine(text: "We are ready. Now we are all ready.", words: 8)])
        XCTAssertEqual(almost.advance(from: 6, heard: ["we", "are", "ready"]), 8, "a word left out the second time")
        let safety = "please stay behind the yellow line until boarding"
        let line = ScriptMatcher(lines: [WrappedLine(text: safety + " again " + safety, words: 17)])
        XCTAssertNil(line.advance(from: 8, heard: ScriptMatcher.tokens(safety)), "a sentence just read that comes again")
        XCTAssertEqual(line.advance(from: 16, heard: ScriptMatcher.tokens(safety)), 17, "its second reading ends the script")
        XCTAssertNil(ScriptMatcher(lines: [WrappedLine(text: "Better teamwork", words: 2)]).advance(from: 0, heard: ["team"]))
        let hyphens = ScriptMatcher(lines: [WrappedLine(text: "state-of-the-art tools", words: 2)])
        XCTAssertEqual(hyphens.advance(from: 0, heard: ["state", "of", "the", "art"]), 4)
        XCTAssertEqual(hyphens.progress(of: 4, total: 2), 1)
        XCTAssertEqual(m.advance(from: m.cursor(at: 23.9), heard: ["reports"]), 24)      // switched to voice in the middle of the last word
    }

    // MARK: Layout

    func testWrappingKeepsWordsAndBlankLines() {
        let w = TextLayout.wrap("one two\n\nthree", fontSize: 22, width: 400)
        XCTAssertEqual(w.lines.map(\.text), ["one two", "", "three"])
        XCTAssertEqual(w.lines.map(\.weight), [2, 1, 1])
        XCTAssertEqual(TextLayout.beats("one two\n\nthree\n").count, 4)
    }

    func testEditingKeepsTheReaderOnTheSameWord() {
        let old = "a b c d e f"
        XCTAssertEqual(TextLayout.carry(3.5, from: old, to: "a b c d e f g h"), 3.5)     // added later
        XCTAssertEqual(TextLayout.carry(3.5, from: old, to: "x y a b c d e f"), 5.5)     // added before
        XCTAssertEqual(TextLayout.carry(3.5, from: old, to: "a b e f"), 2)               // removed here
        XCTAssertEqual(TextLayout.carry(0, from: old, to: "x y a b"), 0)                 // not started yet
    }

    // MARK: Library

    private func temporaryFolder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testVersion1ScriptIsCopiedIn() throws {
        let dir = try temporaryFolder(), old = dir.appendingPathComponent("script.txt")
        try "Hello — wörld\nline 2".write(to: old, atomically: true, encoding: .utf8)
        let library = ScriptLibrary(root: dir)
        XCTAssertEqual(try library.text(XCTUnwrap(library.selected)), "Hello — wörld\nline 2")
        XCTAssertTrue(FileManager.default.fileExists(atPath: old.path))
        XCTAssertEqual(ScriptLibrary(root: dir).scripts.count, 1)                        // only once
    }

    func testVersion1ScriptThatFailsToCopyIsTriedAgain() throws {
        let dir = try temporaryFolder(), old = dir.appendingPathComponent("script.txt")
        try Data([0xFF, 0xFE, 0xD8]).write(to: old)
        var library = ScriptLibrary(root: dir)
        XCTAssertTrue(library.needsMigration)
        let new = try library.add(text: "New")
        try "Old".write(to: old, atomically: true, encoding: .utf8)
        library = ScriptLibrary(root: dir)
        XCTAssertEqual(library.scripts.map(\.title), ["Old", "New"]); XCTAssertEqual(library.selected, new)
        XCTAssertFalse(library.needsMigration)
        XCTAssertEqual(ScriptLibrary(root: dir).scripts.count, 2)
    }

    func testLibraryRoundTripAndUndo() throws {
        let dir = try temporaryFolder()
        var library = ScriptLibrary(root: dir)
        let a = try library.add(text: "First"), b = try library.add(text: "Second")
        try library.setPosition(7, for: a)
        let folder = dir.appendingPathComponent("Scripts").path
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        XCTAssertThrowsError(try library.remove(b))                                      // the file can't go, so the script stays listed
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder)
        XCTAssertEqual(ScriptLibrary(root: dir).scripts.map(\.id), [b, a])
        let removed = try XCTUnwrap(try library.remove(b))
        XCTAssertEqual(ScriptLibrary(root: dir).scripts.map(\.id), [a])
        try library.restore(removed)
        let again = ScriptLibrary(root: dir)
        XCTAssertEqual(again.scripts.map(\.title), ["Second", "First"])
        XCTAssertEqual(again.scripts.last?.position, 7)
        XCTAssertEqual(try again.text(b), "Second")
    }

    func testDamagedIndexAndUnreadableFileLoseNothing() throws {
        let dir = try temporaryFolder()
        var library = ScriptLibrary(root: dir)
        let id = try library.add(text: "Keep me")
        try Data("{".utf8).write(to: dir.appendingPathComponent("library.json"))
        XCTAssertEqual(ScriptLibrary(root: dir).scripts.map(\.title), ["Keep me"])       // rebuilt from the files
        try Data([0xFF, 0xFE, 0xD8]).write(to: dir.appendingPathComponent("Scripts/\(id.uuidString).txt"))
        XCTAssertThrowsError(try library.text(id))                                       // never read as ""
        XCTAssertNil(try library.remove(id)); XCTAssertTrue(library.scripts.isEmpty)     // and it can still leave the list
    }

    func testPreferencesClampAndKeepShortcuts() {
        let name = UUID().uuidString, d = UserDefaults(suiteName: name)!
        defer { d.removePersistentDomain(forName: name) }
        let p = Preferences(defaults: d)
        XCTAssertFalse(p.voice)
        d.set(9999, forKey: "baseWPM"); d.set(2, forKey: "fontSize"); d.set(40, forKey: "lines")
        XCTAssertEqual(p.baseWPM, 240); XCTAssertEqual(p.fontSize, 14); XCTAssertEqual(p.lines, 5)
        var keys = p.hotKeys
        keys[.toggle] = HotKey(code: 0, modifiers: 256)
        p.hotKeys = keys
        XCTAssertEqual(p.hotKeys[.toggle], HotKey(code: 0, modifiers: 256))
        XCTAssertEqual(p.hotKeys[.pause], HotKeyAction.pause.defaultKey)
    }
}
