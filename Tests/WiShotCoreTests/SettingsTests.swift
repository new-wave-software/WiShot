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
        XCTAssertFalse(s.copyOnClickOutside)
        XCTAssertFalse(s.captureCursorScreenOnly)

        s.hotKey = HotKeyCombo(keyCode: 20, modifiers: [.control, .option]) // ⌃⌥3
        s.lastColor = .blue
        s.lastSaveDirectory = URL(fileURLWithPath: "/tmp")
        s.copyOnClickOutside = true
        s.captureCursorScreenOnly = true

        let again = Settings(defaults: defaults)
        XCTAssertEqual(again.hotKey.displayString, "⌃⌥3")
        XCTAssertEqual(again.lastColor, .blue)
        XCTAssertEqual(again.lastSaveDirectory?.path, "/tmp")
        XCTAssertTrue(again.copyOnClickOutside)
        XCTAssertTrue(again.captureCursorScreenOnly)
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
