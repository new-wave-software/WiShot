import Foundation

public struct KeyModifiers: OptionSet, Hashable, Codable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let command = KeyModifiers(rawValue: 1 << 0)
    public static let shift = KeyModifiers(rawValue: 1 << 1)
    public static let option = KeyModifiers(rawValue: 1 << 2)
    public static let control = KeyModifiers(rawValue: 1 << 3)
}

public enum KeyCommand {
    public enum Key: Equatable {
        case escape
        case `return`
        case arrow(SelectionGeometry.Direction)
        case character(Character)
    }

    public struct Input: Equatable {
        public var key: Key
        public var modifiers: KeyModifiers
        public init(key: Key, modifiers: KeyModifiers) { self.key = key; self.modifiers = modifiers }
    }

    public enum Action: Equatable {
        case close, copy, saveAs, quickSave, maximize, undo, redo, confirm
        case nudge(SelectionGeometry.Direction, resize: Bool, step: CGFloat)
        case tool(Tool)
    }

    public static func action(for input: Input) -> Action? {
        let mods = input.modifiers.subtracting(.control)
        switch input.key {
        case .escape: return .close
        case .return: return .confirm
        case .arrow(let dir):
            return .nudge(dir, resize: mods.contains(.shift), step: mods.contains(.option) ? 10 : 1)
        case .character(let ch):
            let lower = Character(ch.lowercased())
            guard mods.contains(.command) else {
                // A bare letter picks a tool.
                guard input.modifiers.isEmpty else { return nil }
                return Tool.allCases.first { $0.hotKey == lower }.map { .tool($0) }
            }
            let shift = mods.contains(.shift)
            switch lower {
            case "c": return .copy
            case "s": return shift ? .quickSave : .saveAs
            case "a": return .maximize
            case "z": return shift ? .redo : .undo
            default: return nil
            }
        }
    }
}
