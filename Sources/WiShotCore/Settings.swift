import Foundation

/// A global hotkey: a virtual key code plus modifiers.
public struct HotKeyCombo: Equatable, Codable {
    public var keyCode: UInt32
    public var modifiers: KeyModifiers

    public init(keyCode: UInt32, modifiers: KeyModifiers) { self.keyCode = keyCode; self.modifiers = modifiers }

    public static let `default` = HotKeyCombo(keyCode: 25, modifiers: [.command, .shift]) // ⌘⇧9
    /// Plain F13, which is what a remapped right Option key sends.
    public static let rightOption = HotKeyCombo(keyCode: KeyRemap.f13KeyCode, modifiers: [])

    public var displayString: String {
        var s = ""
        if modifiers.contains(.control) { s += "⌃" }
        if modifiers.contains(.option) { s += "⌥" }
        if modifiers.contains(.shift) { s += "⇧" }
        if modifiers.contains(.command) { s += "⌘" }
        return s + HotKeyCombo.keyName(for: keyCode)
    }

    static let keyNames: [UInt32: String] = [
        64: "F17", 79: "F18", 80: "F19", 106: "F16",
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E", 15: "R",
        16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8", 29: "0",
        30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\", 43: ",", 44: "/",
        45: "N", 46: "M", 47: ".", 49: "Space", 50: "`", 51: "⌫", 53: "⎋", 96: "F5", 97: "F6", 98: "F7", 99: "F3", 100: "F8", 101: "F9",
        103: "F11", 105: "F13", 107: "F14", 109: "F10", 111: "F12", 113: "F15", 118: "F4", 120: "F2", 122: "F1", 123: "←", 124: "→",
        125: "↓", 126: "↑",
    ]

    public static func keyName(for code: UInt32) -> String { keyNames[code] ?? "Key \(code)" }
}

/// UserDefaults-backed preferences. Pass a suite for tests.
public final class Settings {
    public static let shared = Settings()

    private let defaults: UserDefaults
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    enum Keys {
        static let hotKey = "hotKey"
        static let lastColor = "lastColor"
        static let lastSaveDirectory = "lastSaveDirectory"
        static let launchAtLogin = "launchAtLogin"
        static let rightOptionRemap = "rightOptionRemap"
        static let copyOnClickOutside = "copyOnClickOutside"
        static let captureCursorScreenOnly = "captureCursorScreenOnly"
        static let rightCommandTap = "rightCommandTap"
        static let rightCommandTapIntroduced = "rightCommandTapIntroduced"
    }

    /// The user chose to remap right Option to F13 and use it as the hotkey.
    public var rightOptionRemap: Bool {
        get { defaults.bool(forKey: Keys.rightOptionRemap) }
        set { defaults.set(newValue, forKey: Keys.rightOptionRemap) }
    }

    /// A lone tap on the right Command key starts a capture. On by default.
    public var rightCommandTap: Bool {
        get { defaults.object(forKey: Keys.rightCommandTap) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.rightCommandTap) }
    }

    /// The user has been told about the right Command tap (shown once, on first launch).
    public var rightCommandTapIntroduced: Bool {
        get { defaults.bool(forKey: Keys.rightCommandTapIntroduced) }
        set { defaults.set(newValue, forKey: Keys.rightCommandTapIntroduced) }
    }

    /// Clicking outside an existing selection copies it and closes the overlay instead of starting a new one. On by default.
    public var copyOnClickOutside: Bool {
        get { defaults.object(forKey: Keys.copyOnClickOutside) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Keys.copyOnClickOutside) }
    }

    /// Capture only the screen under the mouse pointer instead of every screen, which is faster.
    public var captureCursorScreenOnly: Bool {
        get { defaults.bool(forKey: Keys.captureCursorScreenOnly) }
        set { defaults.set(newValue, forKey: Keys.captureCursorScreenOnly) }
    }

    /// Human-readable hotkey, naming the right Option key when the remap is in use.
    public var hotKeyDisplayName: String {
        rightOptionRemap && hotKey == .rightOption ? "Right ⌥" : hotKey.displayString
    }

    /// Every way to start a capture, for tooltips and the About panel: "⇧⌘9 or right ⌘".
    public var captureShortcutsDisplayName: String {
        rightCommandTap ? "\(hotKeyDisplayName) or right ⌘" : hotKeyDisplayName
    }

    public var hotKey: HotKeyCombo {
        get {
            guard let data = defaults.data(forKey: Keys.hotKey), let c = try? JSONDecoder().decode(HotKeyCombo.self, from: data) else { return .default }
            return c
        }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: Keys.hotKey) }
    }

    public var lastColor: AnnotationColor {
        get { AnnotationColor(hex: defaults.string(forKey: Keys.lastColor) ?? "") ?? .red }
        set { defaults.set(newValue.hex, forKey: Keys.lastColor) }
    }

    public var lastSaveDirectory: URL? {
        get { defaults.string(forKey: Keys.lastSaveDirectory).map { URL(fileURLWithPath: $0) } }
        set { defaults.set(newValue?.path, forKey: Keys.lastSaveDirectory) }
    }

    public var launchAtLogin: Bool {
        get { defaults.bool(forKey: Keys.launchAtLogin) }
        set { defaults.set(newValue, forKey: Keys.launchAtLogin) }
    }
}
