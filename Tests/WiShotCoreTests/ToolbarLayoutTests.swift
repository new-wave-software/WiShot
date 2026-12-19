import XCTest
@testable import WiShotCore

final class ToolbarLayoutTests: XCTestCase {
    let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
    let size = CGSize(width: 52, height: 400)

    func testRailSitsLeftOfTheSelectionAlignedWithItsTop() {
        let sel = CGRect(x: 300, y: 100, width: 300, height: 500)
        let rail = ToolbarLayout.rail(selection: sel, screen: screen, size: size, gap: 8)
        XCTAssertEqual(rail.maxX, 292)
        XCTAssertEqual(rail.maxY, 600)
    }

    func testRailFlipsToTheRightWhenThereIsNoRoomOnTheLeft() {
        let sel = CGRect(x: 20, y: 300, width: 300, height: 300)
        let rail = ToolbarLayout.rail(selection: sel, screen: screen, size: size, gap: 8)
        XCTAssertEqual(rail.minX, 328)
        XCTAssertEqual(rail.maxY, 600)
    }

    func testRailGoesInsideWhenTheSelectionFillsTheScreen() {
        let rail = ToolbarLayout.rail(selection: screen, screen: screen, size: size, gap: 8)
        XCTAssertEqual(rail.minX, 8)
        XCTAssertEqual(rail.maxY, 800)
    }

    func testRailIsKeptOnScreenForASelectionNearTheBottom() {
        let sel = CGRect(x: 300, y: 0, width: 300, height: 100)
        let rail = ToolbarLayout.rail(selection: sel, screen: screen, size: size, gap: 8)
        XCTAssertEqual(rail.minY, 0)
        XCTAssertEqual(rail.maxX, 292)
        XCTAssertTrue(screen.contains(rail))
    }
}
