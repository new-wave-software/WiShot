import XCTest
@testable import WiShotCore

final class AnnotationDocumentTests: XCTestCase {
    func testAddUndoRedo() {
        var doc = AnnotationDocument()
        XCTAssertFalse(doc.canUndo)
        doc.add(Shape(tool: .line, points: [.zero, CGPoint(x: 10, y: 10)], color: .red))
        doc.add(Shape(tool: .rectangle, points: [.zero, CGPoint(x: 10, y: 10)], color: .red))
        XCTAssertEqual(doc.shapes.count, 2)
        XCTAssertTrue(doc.undo())
        XCTAssertEqual(doc.shapes.count, 1)
        XCTAssertTrue(doc.canRedo)
        XCTAssertTrue(doc.redo())
        XCTAssertEqual(doc.shapes.count, 2)
        XCTAssertFalse(doc.redo())
    }

    func testAddingAfterUndoClearsRedoStack() {
        var doc = AnnotationDocument()
        doc.add(Shape(tool: .pen, points: [.zero], color: .red))
        _ = doc.undo()
        doc.add(Shape(tool: .pen, points: [.zero], color: .red))
        XCTAssertFalse(doc.canRedo)
    }

    func testShapeBoundsForRectangleIsNormalized() {
        let s = Shape(tool: .rectangle, points: [CGPoint(x: 10, y: 10), CGPoint(x: 2, y: 4)], color: .red)
        XCTAssertEqual(s.rect, CGRect(x: 2, y: 4, width: 8, height: 6))
    }

    func testDefaultLineWidthsPerTool() {
        XCTAssertEqual(Tool.marker.defaultLineWidth, 14)
        XCTAssertEqual(Tool.pen.defaultLineWidth, 3)
        XCTAssertTrue(Tool.marker.isTranslucent)
        XCTAssertFalse(Tool.pen.isTranslucent)
    }

    func testPaletteIsRedGreenBlue() {
        XCTAssertEqual(AnnotationColor.palette, [.red, .green, .blue])
        XCTAssertEqual(AnnotationColor.red.hex, "#FF0000")
        XCTAssertEqual(AnnotationColor(hex: "#00ff00"), AnnotationColor(red: 0, green: 1, blue: 0))
    }
}
