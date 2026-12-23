import Foundation

/// Recognizes a lone tap of the right Command key from flags-changed events, so it can start a capture
/// while still working as a normal modifier: right ⌘C, ⌘-click or ⇧⌘ never count as a tap.
public struct RightCommandTapDetector {
    /// Virtual key code macOS reports for right Command.
    public static let keyCode: UInt16 = 54
    /// Device-dependent modifier bits (IOKit's NX_DEVICE*KEYMASK).
    static let rightCommandBit: UInt = 0x10
    static let leftCommandBit: UInt = 0x08
    /// Shift, Control, Option and Fn (device-independent masks).
    static let otherModifiers: UInt = 1 << 17 | 1 << 18 | 1 << 19 | 1 << 23

    /// Holding the key longer than this is not a tap.
    public var maxHold: TimeInterval = 0.5
    private var pressedAt: TimeInterval?

    public init() {}

    /// Feed every flags-changed event: its key code, raw modifier flags and timestamp.
    /// `otherInputWithin(held)` is asked on release whether a key or mouse button went down during the
    /// last `held` seconds. Returns true when the event completes a tap.
    public mutating func handle(keyCode: UInt16, flags: UInt, time: TimeInterval,
                                otherInputWithin: (TimeInterval) -> Bool = { _ in false }) -> Bool {
        guard keyCode == Self.keyCode else {
            pressedAt = nil // another modifier changed: a chord, not a tap
            return false
        }
        if flags & Self.rightCommandBit != 0 {
            let alone = flags & (Self.leftCommandBit | Self.otherModifiers) == 0
            pressedAt = alone ? time : nil
            return false
        }
        defer { pressedAt = nil }
        guard let pressedAt, flags & Self.otherModifiers == 0 else { return false }
        let held = time - pressedAt
        return held >= 0 && held <= maxHold && !otherInputWithin(held)
    }
}
