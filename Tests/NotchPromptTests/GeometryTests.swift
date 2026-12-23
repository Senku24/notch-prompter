import XCTest
@testable import NotchPrompt

final class GeometryTests: XCTestCase {
    func testHangsFromTheNotch() {
        // 14" MacBook Pro: 1512x982 points, 32 pt housing, 200 pt wide.
        let g = NotchGeometry(screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 982), visibleFrame: CGRect(x: 0, y: 0, width: 1512, height: 950),
                              safeAreaTop: 32, auxiliaryTopLeft: CGRect(x: 0, y: 950, width: 656, height: 32),
                              auxiliaryTopRight: CGRect(x: 856, y: 950, width: 656, height: 32))
        XCTAssertEqual(g.tucked, CGSize(width: 200, height: 32))
        let f = g.frame(width: 480, bodyHeight: 120)
        XCTAssertEqual(f, CGRect(x: 516, y: 830, width: 480, height: 152))
    }

    func testUsesTopCentreWithoutANotch() {
        let g = NotchGeometry(screenFrame: CGRect(x: 1512, y: 0, width: 1920, height: 1080), visibleFrame: CGRect(x: 1512, y: 0, width: 1920, height: 1055),
                              safeAreaTop: 0, auxiliaryTopLeft: nil, auxiliaryTopRight: nil)
        XCTAssertFalse(g.hasNotch)
        XCTAssertEqual(g.frame(width: 480, bodyHeight: 120), CGRect(x: 2232, y: 935, width: 480, height: 145))
    }
}
