import CoreGraphics
import Foundation

public enum Tool: String, CaseIterable, Codable, Equatable {
    case pen, line, arrow, rectangle, marker, text

    public var defaultLineWidth: CGFloat {
        switch self {
        case .pen: return 3
        case .line, .arrow: return 3
        case .rectangle: return 2
        case .marker: return 14
        case .text: return 0
        }
    }

    public var isTranslucent: Bool { self == .marker }

    /// The unmodified key that picks this tool while the overlay is up.
    public var hotKey: Character {
        switch self {
        case .pen: return "p"
        case .line: return "l"
        case .arrow: return "a"
        case .rectangle: return "r"
        case .marker: return "m"
        case .text: return "t"
        }
    }

    public var title: String {
        switch self {
        case .pen: return "Pen"
        case .line: return "Line"
        case .arrow: return "Arrow"
        case .rectangle: return "Rectangle"
        case .marker: return "Marker"
        case .text: return "Text"
        }
    }
}

public struct AnnotationColor: Equatable, Codable, Hashable {
    public var red: CGFloat
    public var green: CGFloat
    public var blue: CGFloat

    public init(red: CGFloat, green: CGFloat, blue: CGFloat) {
        self.red = red; self.green = green; self.blue = blue
    }

    public init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255)
    }

    public var hex: String {
        String(format: "#%02X%02X%02X", Int((red * 255).rounded()), Int((green * 255).rounded()), Int((blue * 255).rounded()))
    }

    public var cgColor: CGColor {
        CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [red, green, blue, 1])
            ?? CGColor(red: red, green: green, blue: blue, alpha: 1)
    }

    public static let red = AnnotationColor(hex: "#FF0000")!
    public static let orange = AnnotationColor(hex: "#FF8A00")!
    public static let yellow = AnnotationColor(hex: "#FFE600")!
    public static let green = AnnotationColor(hex: "#2BB534")!
    public static let teal = AnnotationColor(hex: "#00B5AD")!
    public static let blue = AnnotationColor(hex: "#1E6FFF")!
    public static let indigo = AnnotationColor(hex: "#5B37D9")!
    public static let pink = AnnotationColor(hex: "#FF3DA6")!
    public static let brown = AnnotationColor(hex: "#8B5A2B")!
    public static let gray = AnnotationColor(hex: "#8E8E93")!
    public static let black = AnnotationColor(hex: "#000000")!
    public static let white = AnnotationColor(hex: "#FFFFFF")!

    /// The colors offered in the tool rail.
    public static let palette: [AnnotationColor] = [.red, .green, .blue]
}

public struct Shape: Equatable, Codable {
    public var tool: Tool
    public var points: [CGPoint]
    public var color: AnnotationColor
    public var lineWidth: CGFloat
    public var text: String
    public var fontSize: CGFloat

    public init(tool: Tool, points: [CGPoint], color: AnnotationColor, lineWidth: CGFloat? = nil, text: String = "", fontSize: CGFloat = 18) {
        self.tool = tool
        self.points = points
        self.color = color
        self.lineWidth = lineWidth ?? tool.defaultLineWidth
        self.text = text
        self.fontSize = fontSize
    }

    /// Normalized rectangle spanned by the first and last point.
    public var rect: CGRect {
        guard let a = points.first, let b = points.last else { return .zero }
        return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }
}

public struct AnnotationDocument: Equatable {
    public private(set) var shapes: [Shape] = []
    private var redoStack: [Shape] = []

    public init() {}

    public var canUndo: Bool { !shapes.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    public mutating func add(_ shape: Shape) {
        shapes.append(shape)
        redoStack.removeAll()
    }

    @discardableResult
    public mutating func undo() -> Bool {
        guard let last = shapes.popLast() else { return false }
        redoStack.append(last)
        return true
    }

    @discardableResult
    public mutating func redo() -> Bool {
        guard let s = redoStack.popLast() else { return false }
        shapes.append(s)
        return true
    }

    public mutating func clear() { shapes.removeAll(); redoStack.removeAll() }
}
