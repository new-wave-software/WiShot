import XCTest
@testable import WiShotCore

final class KeyCommandTests: XCTestCase {
    func testMappings() {
        XCTAssertEqual(KeyCommand.action(for: .init(key: .escape, modifiers: [])), .close)
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("c"), modifiers: [.command])), .copy)
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("s"), modifiers: [.command])), .saveAs)
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("s"), modifiers: [.command, .shift])), .quickSave)
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("a"), modifiers: [.command])), .maximize)
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("z"), modifiers: [.command])), .undo)
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("z"), modifiers: [.command, .shift])), .redo)
        XCTAssertEqual(KeyCommand.action(for: .init(key: .return, modifiers: [])), .confirm)
        XCTAssertNil(KeyCommand.action(for: .init(key: .character("q"), modifiers: [])))
        XCTAssertNil(KeyCommand.action(for: .init(key: .character("d"), modifiers: [.command])), "no upload hotkeys")
        XCTAssertNil(KeyCommand.action(for: .init(key: .character("p"), modifiers: [.command])), "no print hotkey")
        XCTAssertNil(KeyCommand.action(for: .init(key: .character("e"), modifiers: [.command])))
        XCTAssertNil(KeyCommand.action(for: .init(key: .character("g"), modifiers: [.command])))
    }

    func testUppercaseCharactersAreNormalized() {
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("C"), modifiers: [.command])), .copy)
    }

    func testArrowKeysBecomeNudges() {
        XCTAssertEqual(KeyCommand.action(for: .init(key: .arrow(.left), modifiers: [])), .nudge(.left, resize: false, step: 1))
        XCTAssertEqual(KeyCommand.action(for: .init(key: .arrow(.up), modifiers: [.shift])), .nudge(.up, resize: true, step: 1))
        XCTAssertEqual(KeyCommand.action(for: .init(key: .arrow(.down), modifiers: [.option])), .nudge(.down, resize: false, step: 10))
        XCTAssertEqual(KeyCommand.action(for: .init(key: .arrow(.right), modifiers: [.shift, .option])), .nudge(.right, resize: true, step: 10))
    }

    func testBareLettersPickTools() {
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("p"), modifiers: [])), .tool(.pen))
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("l"), modifiers: [])), .tool(.line))
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("a"), modifiers: [])), .tool(.arrow))
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("R"), modifiers: [])), .tool(.rectangle))
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("m"), modifiers: [])), .tool(.marker))
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("t"), modifiers: [])), .tool(.text))
        XCTAssertNil(KeyCommand.action(for: .init(key: .character("t"), modifiers: [.option])))
        XCTAssertEqual(KeyCommand.action(for: .init(key: .character("a"), modifiers: [.command])), .maximize)
    }
}
