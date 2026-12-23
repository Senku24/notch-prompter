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

    /// Speed changes ease over about 0.12 s, so distances are within a fraction of a word.
    func testPaceHoverAndPause() {
        let e = makeEngine(); e.start()
        advance(e, 3); XCTAssertEqual(e.progress, 6, accuracy: 0.3)            // 120 wpm = 2 words/s
        e.setHovering(true); let a = e.progress
        advance(e, 3); XCTAssertEqual(e.progress - a, 3, accuracy: 0.3)        // half speed
        e.togglePause(); e.setHovering(false); e.adjustSpeed(by: 30)
        let b = e.progress
        advance(e, 60); XCTAssertEqual(e.progress, b)                          // pause wins over everything
        XCTAssertFalse(e.needsTicks)
    }

    func testCountdownThenReadingThenAutoClose() {
        let e = makeEngine(); e.start(countdown: 3)
        advance(e, 1.5); XCTAssertEqual(e.countdown, 2); XCTAssertEqual(e.progress, 0)
        advance(e, 1.6); XCTAssertEqual(e.phase, .running)
        advance(e, 1000); XCTAssertEqual(e.phase, .finished)
        XCTAssertEqual(e.readingPosition, 3)                                   // last line stays put
        advance(e, 4); XCTAssertFalse(e.autoCloseDue)
        advance(e, 1.1); XCTAssertTrue(e.autoCloseDue)
        e.holdOpen(); XCTAssertFalse(e.autoCloseDue)
    }

    func testMinimizeKeepsThePlaceAndFinishingResetsIt() {
        let e = makeEngine(); e.start(); advance(e, 5)
        let place = e.progress
        e.suspend(); advance(e, 100)
        XCTAssertTrue(e.canResume)
        e.start(at: e.progress); XCTAssertEqual(e.progress, place)
        advance(e, 1000); e.suspend()
        XCTAssertEqual(e.progress, 0)
    }

    func testMovingByLinesAndEditingNeverFinishes() {
        let e = makeEngine(); e.start(at: 25)
        e.step(lines: -1); XCTAssertEqual(e.progress, 20)                      // first back to the start of this line
        e.step(lines: -1); XCTAssertEqual(e.progress, 10)
        e.step(lines: 9); XCTAssertEqual(e.progress, 30)
        e.setLines(weights: [5, 5])
        XCTAssertEqual(e.phase, .running); XCTAssertLessThan(e.progress, 10)
        advance(e, 1000); e.step(lines: -1)                                    // from the end screen, carry on reading
        XCTAssertEqual(e.phase, .running)
    }

    func testVoiceMovesOnlyOnMatches() {
        let e = makeEngine(); e.followsVoice = true; e.start()
        advance(e, 30); XCTAssertEqual(e.progress, 0)
        e.follow(to: 12)
        for _ in 0..<240 { advance(e, 1 / 60) }
        XCTAssertEqual(e.progress, 12, accuracy: 0.01)
        e.seek(to: 0); e.follow(to: 9.75)                                      // "state-of-the-" heard, "art" still to come
        for _ in 0..<240 { advance(e, 1 / 60); XCTAssertEqual(e.readingPosition, 0) }
        e.follow(to: 12)
        for _ in 0..<240 { advance(e, 1 / 60) }
        e.setPaused(true); e.follow(to: 30); advance(e, 5)
        XCTAssertEqual(e.progress, 12, accuracy: 0.01)
        e.setPaused(false); e.follow(to: 20); advance(e, 0.2); e.seek(to: 0)    // going back in mid-glide stops there
        for _ in 0..<60 { advance(e, 1 / 60); XCTAssertEqual(e.progress, 0); XCTAssertEqual(e.readingPosition, 0) }
    }
}
