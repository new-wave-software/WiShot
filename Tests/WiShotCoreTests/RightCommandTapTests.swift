import XCTest
@testable import WiShotCore

final class RightCommandTapTests: XCTestCase {
    // Raw NSEvent flags: device-independent Command plus the device-dependent right/left bits.
    let rightDown: UInt = 1 << 20 | 0x10
    let up: UInt = 0
    let rightCmd = RightCommandTapDetector.keyCode
    let leftCmd: UInt16 = 55
    let shift: UInt16 = 56

    func testLoneQuickTapFires() {
        var d = RightCommandTapDetector()
        XCTAssertFalse(d.handle(keyCode: rightCmd, flags: rightDown, time: 10))
        XCTAssertTrue(d.handle(keyCode: rightCmd, flags: up, time: 10.15))
        // A release with no press before it does nothing.
        XCTAssertFalse(d.handle(keyCode: rightCmd, flags: up, time: 11))
    }

    func testLongHoldDoesNotFire() {
        var d = RightCommandTapDetector()
        _ = d.handle(keyCode: rightCmd, flags: rightDown, time: 10)
        XCTAssertFalse(d.handle(keyCode: rightCmd, flags: up, time: 11))
    }

    func testShortcutWithRightCommandDoesNotFire() {
        var d = RightCommandTapDetector()
        _ = d.handle(keyCode: rightCmd, flags: rightDown, time: 10)
        var asked: TimeInterval?
        XCTAssertFalse(d.handle(keyCode: rightCmd, flags: up, time: 10.2) { held in asked = held; return true }) // ⌘C typed meanwhile
        XCTAssertEqual(asked ?? 0, 0.2, accuracy: 1e-9)
    }

    func testChordsWithOtherModifiersDoNotFire() {
        var d = RightCommandTapDetector()
        // Shift already held when right ⌘ goes down.
        XCTAssertFalse(d.handle(keyCode: rightCmd, flags: rightDown | 1 << 17, time: 10))
        XCTAssertFalse(d.handle(keyCode: rightCmd, flags: 1 << 17, time: 10.1))
        // Shift pressed while right ⌘ is down.
        _ = d.handle(keyCode: rightCmd, flags: rightDown, time: 20)
        _ = d.handle(keyCode: shift, flags: rightDown | 1 << 17, time: 20.05)
        _ = d.handle(keyCode: shift, flags: rightDown, time: 20.08)
        XCTAssertFalse(d.handle(keyCode: rightCmd, flags: up, time: 20.1))
        // Left ⌘ held.
        XCTAssertFalse(d.handle(keyCode: rightCmd, flags: rightDown | 0x08, time: 30))
        XCTAssertFalse(d.handle(keyCode: rightCmd, flags: 1 << 20 | 0x08, time: 30.1))
    }

    func testLeftCommandTapDoesNotFire() {
        var d = RightCommandTapDetector()
        XCTAssertFalse(d.handle(keyCode: leftCmd, flags: 1 << 20 | 0x08, time: 10))
        XCTAssertFalse(d.handle(keyCode: leftCmd, flags: up, time: 10.1))
    }
}
