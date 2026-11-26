import XCTest
@testable import NotchPrompt

final class GeometryTests: XCTestCase {
    // 14" MacBook Pro-like: 1512x982 points, 32pt housing, ~200pt wide.
    let notched = NotchGeometry(
        screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: CGRect(x: 0, y: 0, width: 1512, height: 950),
        safeAreaTop: 32,
        auxiliaryTopLeft: CGRect(x: 0, y: 950, width: 656, height: 32),
        auxiliaryTopRight: CGRect(x: 856, y: 950, width: 656, height: 32))

    func testNotchMeasuredFromAuxiliaryAreas() {
        XCTAssertTrue(notched.hasNotch)
        XCTAssertEqual(notched.notchWidth, 200)
        XCTAssertEqual(notched.headerHeight, 32)
        XCTAssertEqual(notched.centerX, 756)
    }

    func testPanelHangsFromScreenTopAndCentersOnNotch() {
        let f = notched.frame(width: 480, bodyHeight: 120)
        XCTAssertEqual(f.maxY, 982)
        XCTAssertEqual(f.midX, 756)
        // first readable line starts immediately below the housing
        XCTAssertEqual(f.maxY - notched.headerHeight, 950)
    }

    func testCollapsedFrameIsExactlyTheHousing() {
        let c = notched.collapsedFrame
        XCTAssertEqual(c.size, CGSize(width: 200, height: 32))
        XCTAssertEqual(c.maxY, 982)
    }

    func testPanelWrapsNotchWiderThanIt() {
        let f = notched.frame(width: 480, bodyHeight: 120)
        XCTAssertLessThan(f.minX, 656)               // reaches left of the notch
        XCTAssertGreaterThan(f.maxX, 856)            // and right of it
    }

    func testNotchlessUsesTopCenterCoveringMenuBar() {
        let g = NotchGeometry(
            screenFrame: CGRect(x: 1512, y: 0, width: 1920, height: 1080),
            visibleFrame: CGRect(x: 1512, y: 0, width: 1920, height: 1055),
            safeAreaTop: 0, auxiliaryTopLeft: nil, auxiliaryTopRight: nil)
        XCTAssertFalse(g.hasNotch)
        let f = g.frame(width: 480, bodyHeight: 120)
        XCTAssertEqual(f.midX, 2472)
        XCTAssertEqual(f.maxY, 1080)                 // flush with the screen top
        XCTAssertEqual(g.headerHeight, 25)           // covers the menu-bar row
    }
}
