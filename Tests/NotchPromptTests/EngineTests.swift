import XCTest
@testable import NotchPrompt

@MainActor
final class EngineTests: XCTestCase {
    var now: TimeInterval = 1000
    func makeEngine(wpm: Int = 120, words: [Double] = [10, 10, 10, 10]) -> PrompterEngine {
        let e = PrompterEngine(baseWPM: wpm, clock: { [unowned self] in self.now })
        e.setLines(weights: words)
        return e
    }
    func advance(_ e: PrompterEngine, _ s: TimeInterval) { now += s; e.tick() }

    func testAdvancesAtBaseRate() {
        let e = makeEngine(wpm: 120); e.start()
        advance(e, 3)                       // 120 wpm = 2 words/s
        XCTAssertEqual(e.progress, 6, accuracy: 1e-9)
    }

    func testHoverHalvesRateAndLeavingRestores() {
        let e = makeEngine(wpm: 120); e.start()
        e.setHovering(true); advance(e, 4)  // 1 word/s
        XCTAssertEqual(e.progress, 4, accuracy: 1e-9)
        e.setHovering(false); advance(e, 1)
        XCTAssertEqual(e.progress, 6, accuracy: 1e-9)
    }

    func testSpeedChangeWhileHoveredAppliesHalfOfNewBase() {
        let e = makeEngine(wpm: 120); e.start()
        e.setHovering(true)
        e.adjustSpeed(by: 40)               // base 160 -> hover 80 wpm
        XCTAssertEqual(e.effectiveWPM, 80)
        advance(e, 3)
        XCTAssertEqual(e.progress, 4, accuracy: 1e-9)
        e.setHovering(false)
        XCTAssertEqual(e.effectiveWPM, 160)  // latest base restored
    }

    func testPauseWinsOverHoverAndSpeedChanges() {
        let e = makeEngine(); e.start(); advance(e, 2)
        let p = e.progress
        e.togglePause()
        e.setHovering(true); e.adjustSpeed(by: 30); e.setHovering(false)
        advance(e, 10)
        XCTAssertEqual(e.progress, p, accuracy: 1e-9)
        XCTAssertEqual(e.effectiveWPM, 0)
    }

    func testLeavingWhilePausedStaysPaused() {
        let e = makeEngine(); e.start(); e.setHovering(true); e.togglePause()
        e.setHovering(false)
        XCTAssertTrue(e.isPaused)
        advance(e, 5)
        XCTAssertEqual(e.progress, 0, accuracy: 1e-9)
    }

    func testResumeContinuesFromSamePosition() {
        let e = makeEngine(wpm: 120); e.start(); advance(e, 2)
        e.togglePause(); advance(e, 100); e.togglePause()
        XCTAssertEqual(e.progress, 4, accuracy: 1e-9)
        advance(e, 1)
        XCTAssertEqual(e.progress, 6, accuracy: 1e-9)
    }

    func testSpeedClampsAndSteps() {
        let e = makeEngine(wpm: 140)
        e.adjustSpeed(by: 10); XCTAssertEqual(e.baseWPM, 150)
        for _ in 0..<50 { e.adjustSpeed(by: 10) }; XCTAssertEqual(e.baseWPM, 240)
        for _ in 0..<50 { e.adjustSpeed(by: -10) }; XCTAssertEqual(e.baseWPM, 60)
    }

    func testStopsAtFinalLineAndReplays() {
        let e = makeEngine(wpm: 120); e.start(); advance(e, 1000)
        XCTAssertEqual(e.phase, .finished)
        XCTAssertEqual(e.displayLinePosition, 3, accuracy: 1e-9)   // last line stays in reading slot
        e.replay()
        XCTAssertEqual(e.phase, .running)
        XCTAssertEqual(e.progress, 0)
    }

    func testLinePositionMapsWordsToLines() {
        let e = makeEngine(wpm: 60, words: [4, 2, 4]); e.start()
        advance(e, 5)                        // 1 word/s -> 5 words: line 1 half read
        XCTAssertEqual(e.linePosition, 1.5, accuracy: 1e-9)
    }

    func testRewrapKeepsWordProgress() {
        let e = makeEngine(wpm: 60, words: [5, 5, 5, 5]); e.start(); advance(e, 7)
        e.setLines(weights: [10, 10])
        XCTAssertEqual(e.progress, 7, accuracy: 1e-9)
        XCTAssertEqual(e.linePosition, 0.7, accuracy: 1e-9)
    }

    func testCannotStartWithoutText() {
        let e = makeEngine(words: []); e.start()
        XCTAssertEqual(e.phase, .idle)
    }

    func testTogglePauseIgnoredWhenNotRunning() {
        let e = makeEngine(); e.togglePause()
        XCTAssertFalse(e.isPaused)
    }

    func testAutoCloseCountdownRunsFiveSeconds() {
        let e = makeEngine(wpm: 120); e.start(); advance(e, 1000)
        XCTAssertEqual(e.phase, .finished)
        XCTAssertEqual(e.closeRemaining ?? -1, 5, accuracy: 0.01)
        advance(e, 3)
        XCTAssertEqual(e.closeRemaining ?? -1, 2, accuracy: 0.01)
        XCTAssertFalse(e.autoCloseDue)
        advance(e, 2.1)
        XCTAssertTrue(e.autoCloseDue)
    }

    func testHoldOpenCancelsAutoClose() {
        let e = makeEngine(wpm: 120); e.start(); advance(e, 1000); advance(e, 2)
        e.holdOpen()
        advance(e, 60)
        XCTAssertFalse(e.autoCloseDue)
        XCTAssertNil(e.closeRemaining)
        XCTAssertEqual(e.phase, .finished)
        e.replay()
        XCTAssertFalse(e.autoCloseHeld)   // fresh run counts down again
    }
}
