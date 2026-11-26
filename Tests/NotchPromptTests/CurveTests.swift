import XCTest
@testable import NotchPrompt

final class CurveTests: XCTestCase {
    func testEndpoints() {
        for c in [Curves.easeOutCubic, Curves.easeInOutCubic, { Curves.easeOutBack($0) }] as [(Double) -> Double] {
            XCTAssertEqual(c(0), 0, accuracy: 1e-9)
            XCTAssertEqual(c(1), 1, accuracy: 1e-9)
        }
    }
    func testEaseOutBackOvershootsThenSettles() {
        let peak = stride(from: 0.0, through: 1.0, by: 0.01).map { Curves.easeOutBack($0) }.max()!
        XCTAssertGreaterThan(peak, 1.0)
        XCTAssertLessThan(peak, 1.15)
    }
    func testLerpKeepsTopEdgeFixedWhenGrowingFromTop() {
        let a = CGRect(x: 100, y: 950, width: 200, height: 32)      // top = 982
        let b = CGRect(x: 0, y: 830, width: 480, height: 152)       // top = 982
        for t in [0.0, 0.3, 0.7, 1.0, 1.08] {
            XCTAssertEqual(FrameAnimator.lerp(a, b, t).maxY, 982, accuracy: 1e-6)
        }
    }
}
