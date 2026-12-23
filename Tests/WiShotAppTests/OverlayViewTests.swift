import AppKit
import XCTest
import WiShotCore
@testable import WiShot

/// Drives the capture overlay offscreen with synthetic events (no Screen Recording permission needed).
@MainActor
final class OverlayViewTests: XCTestCase {
    var window: NSWindow!
    var view: OverlayView!
    var session: CaptureSession!

    override func setUp() async throws {
        let ctx = CGContext(data: nil, width: 400, height: 300, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.9, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 300))
        let capture = ScreenCapture(screen: NSScreen.main!, image: ctx.makeImage()!)
        let suite = "com.new-wave-software.WiShot.apptests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let settings = WiShotCore.Settings(defaults: defaults)
        settings.copyOnClickOutside = false // most tests drag new selections; the click-outside test turns it on
        session = CaptureSession(captures: [capture], settings: settings)
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300), styleMask: .borderless, backing: .buffered, defer: false)
        view = OverlayView(frame: NSRect(x: 0, y: 0, width: 400, height: 300), capture: capture, session: session)
        window.contentView = view
    }

    override func tearDown() async throws {
        window.orderOut(nil)
        window = nil
    }

    private func mouse(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat, flags: NSEvent.ModifierFlags = []) -> NSEvent {
        NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: y), modifierFlags: flags, timestamp: 0,
                           windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
    }

    private func drag(from a: CGPoint, to b: CGPoint) {
        view.mouseDown(with: mouse(.leftMouseDown, a.x, a.y))
        view.mouseDragged(with: mouse(.leftMouseDragged, (a.x + b.x) / 2, (a.y + b.y) / 2))
        view.mouseDragged(with: mouse(.leftMouseDragged, b.x, b.y))
        view.mouseUp(with: mouse(.leftMouseUp, b.x, b.y))
    }

    private func key(_ chars: String, code: UInt16, flags: NSEvent.ModifierFlags = []) -> NSEvent {
        NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: window.windowNumber,
                         context: nil, characters: chars, charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code)!
    }

    func testDragCreatesSelectionAndPlacesToolbars() {
        XCTAssertNil(view.selection)
        drag(from: CGPoint(x: 40, y: 20), to: CGPoint(x: 240, y: 280))
        XCTAssertEqual(view.selection, CGRect(x: 40, y: 20, width: 200, height: 260))
        XCTAssertTrue(session.activeView === view)

        // The rail sits next to the selection. There is no room on its left (40 pt), so it goes on the right.
        let rail = view.subviews.compactMap { $0 as? ToolRail }.first!
        XCTAssertFalse(rail.isHidden)
        XCTAssertEqual(rail.frame.minX, 248, "8 pt right of the selection")
        XCTAssertEqual(rail.frame.width, 52)
        XCTAssertEqual(rail.toolButtons.count, 6)
        XCTAssertEqual(rail.colorButtons.map(\.color), [.red, .green, .blue])

        // A new selection (started outside the old one) with room below and none on the right.
        drag(from: CGPoint(x: 300, y: 100), to: CGPoint(x: 390, y: 280))
        XCTAssertEqual(view.selection, CGRect(x: 300, y: 100, width: 90, height: 180))
        XCTAssertEqual(rail.frame.maxX, 292, "room on the left now: 8 pt left of the selection")
    }

    func testClickWithoutDragLeavesNoSelection() {
        view.mouseDown(with: mouse(.leftMouseDown, 50, 50))
        view.mouseUp(with: mouse(.leftMouseUp, 50, 50))
        XCTAssertNil(view.selection)
    }

    func testMoveResizeAndKeyboardNudge() {
        drag(from: CGPoint(x: 40, y: 60), to: CGPoint(x: 240, y: 200))
        // Drag inside to move.
        drag(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 110, y: 90))
        XCTAssertEqual(view.selection, CGRect(x: 50, y: 50, width: 200, height: 140))
        // Drag the right edge handle to resize.
        drag(from: CGPoint(x: 250, y: 120), to: CGPoint(x: 270, y: 120))
        XCTAssertEqual(view.selection?.width, 220)
        // Arrow keys.
        view.keyDown(with: key("", code: 124))                      // →
        XCTAssertEqual(view.selection?.minX, 51)
        view.keyDown(with: key("", code: 126, flags: [.shift, .option])) // ⇧⌥↑ grows height by 10
        XCTAssertEqual(view.selection?.height, 150)
        // ⌘A maximizes.
        view.keyDown(with: key("a", code: 0, flags: .command))
        XCTAssertEqual(view.selection, view.bounds)
    }

    func testDrawingToolsAddShapesAndUndoWorks() {
        drag(from: CGPoint(x: 20, y: 20), to: CGPoint(x: 380, y: 280))
        session.currentTool = .pen
        drag(from: CGPoint(x: 50, y: 50), to: CGPoint(x: 150, y: 120))
        session.currentTool = .arrow
        drag(from: CGPoint(x: 60, y: 200), to: CGPoint(x: 300, y: 220))
        session.currentTool = .rectangle
        drag(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 200, y: 180))
        XCTAssertEqual(view.selection, CGRect(x: 20, y: 20, width: 360, height: 260), "drawing never moves the selection")

        let image = view.composeImage()!
        XCTAssertEqual(image.width, 360)
        XCTAssertEqual(image.height, 260)
        // The arrow was drawn in red over the blue background: sample the shaft.
        let probe = CGContext(data: nil, width: 360, height: 260, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        probe.draw(image, in: CGRect(x: 0, y: 0, width: 360, height: 260))
        let data = probe.data!.assumingMemoryBound(to: UInt8.self)
        // Shaft midpoint: (180, 210) in view -> (160, 190) in crop, y-up -> row 260-1-190.
        let idx = (260 - 1 - 190) * probe.bytesPerRow + 160 * 4
        XCTAssertGreaterThan(data[idx], 200, "red channel of the arrow")
        XCTAssertLessThan(data[idx + 2], 120, "blue background covered")

        view.keyDown(with: key("z", code: 6, flags: .command))
        view.keyDown(with: key("z", code: 6, flags: .command))
        view.keyDown(with: key("z", code: 6, flags: .command))
        let plain = view.composeImage()!
        let probe2 = CGContext(data: nil, width: 360, height: 260, bitsPerComponent: 8, bytesPerRow: 0,
                               space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        probe2.draw(plain, in: CGRect(x: 0, y: 0, width: 360, height: 260))
        let d2 = probe2.data!.assumingMemoryBound(to: UInt8.self)
        XCTAssertLessThan(d2[idx], 120, "after undo the arrow is gone")
        view.keyDown(with: key("z", code: 6, flags: [.command, .shift]))
        XCTAssertTrue(view.composeImage() != nil)
    }

    func testTextToolCommitsOnReturn() {
        drag(from: CGPoint(x: 20, y: 20), to: CGPoint(x: 380, y: 280))
        session.currentTool = .text
        view.mouseDown(with: mouse(.leftMouseDown, 100, 200))
        view.mouseUp(with: mouse(.leftMouseUp, 100, 200))
        let editor = view.subviews.compactMap { $0 as? TextEditor }.first
        XCTAssertNotNil(editor, "clicking with the text tool opens an inline editor")
        editor?.stringValue = "Hello"
        editor?.onCommit?()
        // Typed local: inside XCTAssertNil's `Any?` autoclosure, older compilers resolve
        // `.first` to the `first(where:)` method reference, which is never nil.
        let remaining: TextEditor? = view.subviews.compactMap { $0 as? TextEditor }.first
        XCTAssertNil(remaining, "committing removes the inline editor")
        let image = view.composeImage()!
        XCTAssertEqual(image.width, 360)
    }

    func testNewSelectionOutsideDiscardsAnnotations() {
        drag(from: CGPoint(x: 20, y: 20), to: CGPoint(x: 200, y: 200))
        session.currentTool = .pen
        drag(from: CGPoint(x: 50, y: 50), to: CGPoint(x: 150, y: 120))
        session.currentTool = nil
        drag(from: CGPoint(x: 250, y: 220), to: CGPoint(x: 390, y: 290))
        XCTAssertEqual(view.selection, CGRect(x: 250, y: 220, width: 140, height: 70))
        let rail = view.subviews.compactMap { $0 as? ToolRail }.first!
        XCTAssertEqual(rail.frame.maxX, 242, "8 pt left of the selection")
        XCTAssertTrue(view.bounds.contains(rail.frame) || rail.frame.height > view.bounds.height)
    }

    func testClickOutsideCopiesAndClosesWhenEnabled() {
        var copied: CGImage?
        var finished = false
        session.copyImage = { copied = $0 }
        session.onFinish = { finished = true }
        drag(from: CGPoint(x: 40, y: 40), to: CGPoint(x: 140, y: 120))

        // Off: a click outside starts a new selection.
        view.mouseDown(with: mouse(.leftMouseDown, 300, 250))
        view.mouseUp(with: mouse(.leftMouseUp, 300, 250))
        XCTAssertNil(copied)
        XCTAssertFalse(finished)

        session.settings.copyOnClickOutside = true
        drag(from: CGPoint(x: 40, y: 40), to: CGPoint(x: 140, y: 120))
        // A click inside still moves the selection.
        view.mouseDown(with: mouse(.leftMouseDown, 80, 80))
        view.mouseUp(with: mouse(.leftMouseUp, 80, 80))
        XCTAssertNil(copied)

        view.mouseDown(with: mouse(.leftMouseDown, 300, 250))
        XCTAssertEqual(copied?.width, 100)
        XCTAssertTrue(finished)
    }

    func testOverlayDrawsOffscreenWithoutCrashing() {
        drag(from: CGPoint(x: 40, y: 60), to: CGPoint(x: 240, y: 200))
        let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: rep)
        XCTAssertEqual(rep.pixelsWide, Int(400 * (window.backingScaleFactor)))
    }

    func testKeyEventMapping() {
        XCTAssertEqual(KeyCommand.action(for: OverlayView.input(from: key("", code: 53))), .close)
        XCTAssertEqual(KeyCommand.action(for: OverlayView.input(from: key("s", code: 1, flags: .command))), .saveAs)
        XCTAssertEqual(KeyCommand.action(for: OverlayView.input(from: key("\r", code: 36))), .confirm)
        XCTAssertEqual(KeyCommand.action(for: OverlayView.input(from: key("r", code: 15))), .tool(.rectangle))
    }

    func testLetterKeysPickAndToggleToolsOnceThereIsASelection() {
        view.keyDown(with: key("a", code: 0))
        XCTAssertNil(session.currentTool, "no selection yet")
        drag(from: CGPoint(x: 100, y: 40), to: CGPoint(x: 300, y: 200))
        view.keyDown(with: key("a", code: 0))
        XCTAssertEqual(session.currentTool, .arrow)
        view.keyDown(with: key("m", code: 46))
        XCTAssertEqual(session.currentTool, .marker)
        view.keyDown(with: key("m", code: 46))
        XCTAssertNil(session.currentTool, "the same key again drops the tool")
    }
}
