import XCTest
@testable import WiShotCore

final class SettingsTests: XCTestCase {
    func testDefaultsAndPersistence() {
        let suite = "com.new-wave-software.WiShot.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let s = Settings(defaults: defaults)
        XCTAssertEqual(s.hotKey, HotKeyCombo(keyCode: 25, modifiers: [.command, .shift])) // ⌘⇧9
        XCTAssertEqual(s.hotKey.displayString, "⇧⌘9")
        XCTAssertEqual(s.lastColor, .red)
        XCTAssertTrue(s.copyOnClickOutside)
        XCTAssertFalse(s.captureCursorScreenOnly)
        XCTAssertTrue(s.rightCommandTap)
        XCTAssertFalse(s.rightCommandTapIntroduced)
        XCTAssertEqual(s.captureShortcutsDisplayName, "⇧⌘9 or right ⌘")

        s.hotKey = HotKeyCombo(keyCode: 20, modifiers: [.control, .option]) // ⌃⌥3
        s.lastColor = .blue
        s.lastSaveDirectory = URL(fileURLWithPath: "/tmp")
        s.copyOnClickOutside = false
        s.captureCursorScreenOnly = true
        s.rightCommandTap = false
        s.rightCommandTapIntroduced = true

        let again = Settings(defaults: defaults)
        XCTAssertEqual(again.hotKey.displayString, "⌃⌥3")
        XCTAssertEqual(again.lastColor, .blue)
        XCTAssertEqual(again.lastSaveDirectory?.path, "/tmp")
        XCTAssertFalse(again.copyOnClickOutside)
        XCTAssertTrue(again.captureCursorScreenOnly)
        XCTAssertFalse(again.rightCommandTap)
        XCTAssertTrue(again.rightCommandTapIntroduced)
        XCTAssertEqual(again.captureShortcutsDisplayName, "⌃⌥3")
    }

    func testRightOptionRemapNamesTheHotKey() {
        let suite = "com.new-wave-software.WiShot.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let s = Settings(defaults: defaults)
        XCTAssertFalse(s.rightOptionRemap)
        XCTAssertEqual(s.hotKeyDisplayName, "⇧⌘9")
        s.rightOptionRemap = true
        s.hotKey = .rightOption
        XCTAssertEqual(s.hotKey.displayString, "F13")
        XCTAssertEqual(s.hotKeyDisplayName, "Right ⌥")
        XCTAssertEqual(HotKeyCombo(keyCode: 80, modifiers: []).displayString, "F19")
    }
}
