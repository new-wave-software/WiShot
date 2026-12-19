import XCTest
@testable import WiShotCore

final class SelectionGeometryTests: XCTestCase {
    let bounds = CGRect(x: 0, y: 0, width: 1000, height: 800)

    func testRectFromTwoPointsIsNormalizedAndClamped() {
        let r = SelectionGeometry.rect(from: CGPoint(x: 300, y: 200), to: CGPoint(x: -50, y: 900), in: bounds)
        XCTAssertEqual(r, CGRect(x: 0, y: 200, width: 300, height: 600))
    }

    func testHitTestHandlesAndRegions() {
        let sel = CGRect(x: 100, y: 100, width: 200, height: 100)
        XCTAssertEqual(SelectionGeometry.hitTest(CGPoint(x: 100, y: 100), in: sel, tolerance: 6), .handle(.bottomLeft))
        XCTAssertEqual(SelectionGeometry.hitTest(CGPoint(x: 300, y: 200), in: sel, tolerance: 6), .handle(.topRight))
        XCTAssertEqual(SelectionGeometry.hitTest(CGPoint(x: 200, y: 200), in: sel, tolerance: 6), .handle(.top))
        XCTAssertEqual(SelectionGeometry.hitTest(CGPoint(x: 300, y: 150), in: sel, tolerance: 6), .handle(.right))
        XCTAssertEqual(SelectionGeometry.hitTest(CGPoint(x: 200, y: 150), in: sel, tolerance: 6), .inside)
        XCTAssertEqual(SelectionGeometry.hitTest(CGPoint(x: 10, y: 10), in: sel, tolerance: 6), .outside)
    }

    func testResizeByHandleKeepsRectNormalized() {
        let sel = CGRect(x: 100, y: 100, width: 200, height: 100)
        // Drag the right edge past the left edge.
        let r = SelectionGeometry.resize(sel, handle: .right, by: CGVector(dx: -250, dy: 0), in: bounds)
        XCTAssertEqual(r, CGRect(x: 50, y: 100, width: 50, height: 100))
    }

    func testResizeTopRightHandle() {
        let sel = CGRect(x: 100, y: 100, width: 200, height: 100)
        let r = SelectionGeometry.resize(sel, handle: .topRight, by: CGVector(dx: 20, dy: 30), in: bounds)
        XCTAssertEqual(r, CGRect(x: 100, y: 100, width: 220, height: 130))
    }

    func testMoveIsClampedInsideBounds() {
        let sel = CGRect(x: 900, y: 700, width: 200, height: 200)
        let r = SelectionGeometry.move(sel, by: CGVector(dx: 50, dy: 50), in: bounds)
        XCTAssertEqual(r, CGRect(x: 800, y: 600, width: 200, height: 200))
    }

    func testKeyboardNudgeMovesAndResizes() {
        let sel = CGRect(x: 100, y: 100, width: 200, height: 100)
        XCTAssertEqual(SelectionGeometry.nudge(sel, direction: .right, resize: false, step: 1, in: bounds),
                       CGRect(x: 101, y: 100, width: 200, height: 100))
        XCTAssertEqual(SelectionGeometry.nudge(sel, direction: .up, resize: false, step: 10, in: bounds),
                       CGRect(x: 100, y: 110, width: 200, height: 100))
        XCTAssertEqual(SelectionGeometry.nudge(sel, direction: .right, resize: true, step: 5, in: bounds),
                       CGRect(x: 100, y: 100, width: 205, height: 100))
        XCTAssertEqual(SelectionGeometry.nudge(sel, direction: .left, resize: true, step: 5, in: bounds),
                       CGRect(x: 100, y: 100, width: 195, height: 100))
        XCTAssertEqual(SelectionGeometry.nudge(sel, direction: .down, resize: true, step: 5, in: bounds),
                       CGRect(x: 100, y: 100, width: 200, height: 95))
    }

    func testResizeNeverGoesBelowOnePixel() {
        let sel = CGRect(x: 100, y: 100, width: 3, height: 3)
        let r = SelectionGeometry.nudge(sel, direction: .left, resize: true, step: 10, in: bounds)
        XCTAssertEqual(r.width, 1)
    }

    func testHandlePositions() {
        let sel = CGRect(x: 0, y: 0, width: 10, height: 20)
        XCTAssertEqual(SelectionGeometry.Handle.topLeft.point(in: sel), CGPoint(x: 0, y: 20))
        XCTAssertEqual(SelectionGeometry.Handle.bottom.point(in: sel), CGPoint(x: 5, y: 0))
    }
}
