import Foundation

/// System-level remap of the right Option key to F13 through `hidutil`, so a single tap on
/// right Option can drive the (modifier-less) F13 hotkey without any Accessibility permission.
public enum KeyRemap {
    /// HID usage 0x07/0xE6: Keyboard Right Alt (Option).
    public static let rightOptionUsage: UInt64 = 0x7000000E6
    /// HID usage 0x07/0x68: Keyboard F13.
    public static let f13Usage: UInt64 = 0x700000068
    /// Virtual key code macOS reports for F13.
    public static let f13KeyCode: UInt32 = 105

    public static let launchAgentLabel = "com.new-wave-software.WiShot.keyremap"
    public static let hidutilPath = "/usr/bin/hidutil"

    public static let mappingJSON = "{\"UserKeyMapping\":[{\"HIDKeyboardModifierMappingSrc\":0x7000000E6,\"HIDKeyboardModifierMappingDst\":0x700000068}]}"
    public static let clearJSON = "{\"UserKeyMapping\":[]}"

    public static func hidutilArguments(enable: Bool) -> [String] {
        ["property", "--set", enable ? mappingJSON : clearJSON]
    }

    public static let getArguments = ["property", "--get", "UserKeyMapping"]

    /// True when `hidutil property --get UserKeyMapping` output contains our mapping.
    public static func isActive(in output: String) -> Bool {
        let lower = output.lowercased()
        func mentions(_ usage: UInt64) -> Bool {
            lower.contains(String(usage)) || lower.contains("0x" + String(usage, radix: 16))
        }
        return mentions(rightOptionUsage) && mentions(f13Usage)
    }

    /// LaunchAgent that re-applies the mapping at login (hidutil settings do not survive a reboot).
    public static func launchAgentPlist() throws -> Data {
        let dict: [String: Any] = [
            "Label": launchAgentLabel,
            "ProgramArguments": [hidutilPath] + hidutilArguments(enable: true),
            "RunAtLoad": true,
        ]
        return try PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0)
    }
}
