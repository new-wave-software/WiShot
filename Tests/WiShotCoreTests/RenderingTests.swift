import XCTest
@testable import WiShotCore

final class RenderingTests: XCTestCase {
    func makeContext(_ w: Int, _ h: Int) -> CGContext {
        CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }

    func pixel(_ ctx: CGContext, _ x: Int, _ y: Int) -> (r: UInt8, g: UInt8, b: UInt8, a: UInt8) {
        let data = ctx.data!.assumingMemoryBound(to: UInt8.self)
        let i = (ctx.height - 1 - y) * ctx.bytesPerRow + x * 4 // y-up lookup
        return (data[i], data[i + 1], data[i + 2], data[i + 3])
    }

    func testRectangleStrokesBorderOnly() {
        let ctx = makeContext(100, 100)
        AnnotationRenderer.draw(Shape(tool: .rectangle, points: [CGPoint(x: 10, y: 10), CGPoint(x: 60, y: 60)], color: .red, lineWidth: 4), in: ctx)
        let border = pixel(ctx, 11, 30)
        XCTAssertEqual(border.r, 255); XCTAssertEqual(border.g, 0); XCTAssertEqual(border.a, 255)
        XCTAssertEqual(pixel(ctx, 35, 35).a, 0, "inside should stay transparent")
    }

    func testMarkerIsTranslucent() {
        let ctx = makeContext(100, 100)
        AnnotationRenderer.draw(Shape(tool: .marker, points: [CGPoint(x: 0, y: 50), CGPoint(x: 100, y: 50)], color: .yellow), in: ctx)
        let p = pixel(ctx, 50, 50)
        XCTAssertGreaterThan(p.a, 60)
        XCTAssertLessThan(p.a, 200)
    }

    func testArrowPaintsHeadAtTip() {
        let ctx = makeContext(100, 100)
        AnnotationRenderer.draw(Shape(tool: .arrow, points: [CGPoint(x: 10, y: 50), CGPoint(x: 90, y: 50)], color: .blue), in: ctx)
        XCTAssertGreaterThan(pixel(ctx, 85, 50).a, 200, "tip region is filled")
        XCTAssertGreaterThan(pixel(ctx, 78, 54).a, 100, "head is wider than the shaft")
        XCTAssertEqual(pixel(ctx, 40, 58).a, 0, "shaft is thin")
    }

    func testPenAndLineAndTextDrawSomething() {
        for shape in [
            Shape(tool: .pen, points: [CGPoint(x: 5, y: 5), CGPoint(x: 20, y: 40), CGPoint(x: 50, y: 50), CGPoint(x: 90, y: 90)], color: .green),
            Shape(tool: .line, points: [CGPoint(x: 5, y: 95), CGPoint(x: 95, y: 5)], color: .green),
            Shape(tool: .text, points: [CGPoint(x: 5, y: 90)], color: .black, text: "Hi there", fontSize: 24),
        ] {
            let ctx = makeContext(100, 100)
            AnnotationRenderer.draw(shape, in: ctx)
            let data = ctx.data!.assumingMemoryBound(to: UInt8.self)
            let painted = (0..<(ctx.bytesPerRow * ctx.height / 4)).contains { data[$0 * 4 + 3] > 0 }
            XCTAssertTrue(painted, "\(shape.tool) painted nothing")
        }
        XCTAssertGreaterThan(AnnotationRenderer.textSize("Hello", fontSize: 18).width, 20)
    }

    func testComposerCropsWithScaleAndBurnsAnnotations() throws {
        // 200x100 px screenshot of a 100x50 pt view at 2x: left half red, right half blue.
        let ctx = makeContext(200, 100)
        ctx.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 1, alpha: 1)); ctx.fill(CGRect(x: 100, y: 0, width: 100, height: 100))
        let screenshot = ctx.makeImage()!

        // Select the top-right quarter in points.
        let selection = CGRect(x: 50, y: 25, width: 50, height: 25)
        var doc = AnnotationDocument()
        doc.add(Shape(tool: .rectangle, points: [CGPoint(x: 55, y: 30), CGPoint(x: 95, y: 45)], color: .green, lineWidth: 2))
        let out = try ImageComposer.compose(screenshot: screenshot, selection: selection, document: doc, viewSize: CGSize(width: 100, height: 50), scale: 2)
        XCTAssertEqual(out.width, 100)
        XCTAssertEqual(out.height, 50)

        let check = makeContext(100, 50)
        check.draw(out, in: CGRect(x: 0, y: 0, width: 100, height: 50))
        let bg = pixel(check, 50, 25)
        XCTAssertEqual(bg.b, 255, "selection came from the blue half")
        // Rectangle left edge at x=55pt -> (55-50)*2 = 10px, line width 2pt -> 4px wide, inset by half: pixels 10..13.
        let edge = pixel(check, 11, 25)
        XCTAssertGreaterThan(edge.g, 150, "annotation burnt in")

        let png = try ImageComposer.pngData(out)
        XCTAssertEqual(Array(png.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
    }

    func testComposerWithoutAnnotationsReturnsPlainCrop() throws {
        let ctx = makeContext(40, 40)
        ctx.setFillColor(CGColor(red: 0, green: 1, blue: 0, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 40, height: 40))
        let out = try ImageComposer.compose(screenshot: ctx.makeImage()!, selection: CGRect(x: 0, y: 0, width: 10, height: 10), document: AnnotationDocument(), viewSize: CGSize(width: 40, height: 40), scale: 1)
        XCTAssertEqual(out.width, 10)
        XCTAssertEqual(out.height, 10)
    }
}
