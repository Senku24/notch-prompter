import XCTest
@testable import NotchPrompt

final class LayoutAndStoreTests: XCTestCase {
    func testWrapPreservesAllWords() {
        let text = "The quick brown fox jumps over the lazy dog and keeps running far away"
        let w = TextLayout.wrap(text, fontSize: 22, width: 200)
        XCTAssertGreaterThan(w.lines.count, 2)
        XCTAssertEqual(w.lines.reduce(0) { $0 + $1.words }, TextLayout.wordCount(text))
    }

    func testBlankLinesBecomeBeats() {
        let w = TextLayout.wrap("one two\n\nthree", fontSize: 22, width: 400)
        XCTAssertEqual(w.lines.map(\.text), ["one two", "", "three"])
        XCTAssertEqual(w.lines.map(\.weight), [2, 1, 1])
    }

    func testScriptRoundTripsAtomically() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = ScriptStore(directory: dir)
        XCTAssertEqual(store.load(), "")
        try store.save("hello — wörld\nline 2")
        XCTAssertEqual(ScriptStore(directory: dir).load(), "hello — wörld\nline 2")
        try store.save("v2")
        XCTAssertEqual(store.load(), "v2")
    }

    func testPreferencesDefaultsAndClamping() {
        let d = UserDefaults(suiteName: UUID().uuidString)!
        var p = Preferences(defaults: d)
        XCTAssertEqual(p.baseWPM, 140)
        XCTAssertEqual(p.fontSize, 22)
        p.baseWPM = 9999; XCTAssertEqual(p.baseWPM, 240)
        p.fontSize = 2; XCTAssertEqual(p.fontSize, 14)
    }
}
