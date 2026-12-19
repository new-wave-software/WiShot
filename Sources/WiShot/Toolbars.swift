import AppKit
import WiShotCore

/// Colors shared by the overlay chrome.
enum Theme {
    /// The yellow accent for active tools, Copy, and the selection border and handles.
    static let accent = NSColor(srgbRed: 1, green: 0.769, blue: 0, alpha: 1)
    /// Graphite panel behind the rail and labels; also the ink on top of the accent.
    static let panel = NSColor(srgbRed: 0.09, green: 0.086, blue: 0.102, alpha: 1)
    static let text = NSColor(srgbRed: 0.93, green: 0.92, blue: 0.95, alpha: 1)
}

/// Dark rounded vertical strip hosting the rail's buttons.
class ToolbarStrip: NSView {
    let stack = NSStackView()

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = Theme.panel.cgColor
        layer?.cornerRadius = 12
        layer?.borderWidth = 1
        layer?.borderColor = NSColor(calibratedWhite: 1, alpha: 0.1).cgColor
        shadow = NSShadow()
        shadow?.shadowBlurRadius = 16
        shadow?.shadowOffset = NSSize(width: 0, height: -6)
        shadow?.shadowColor = NSColor(calibratedWhite: 0, alpha: 0.5)
        stack.orientation = .vertical
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 7, left: 7, bottom: 7, right: 7)
        stack.alignment = .centerX
        // The strip's frame is set by ToolbarLayout from `fittingSize`; the stack is only pinned at
        // the top-left so it sizes itself from its content and never conflicts with that frame.
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    override var fittingSize: NSSize { stack.fittingSize }

    func addSeparator() {
        let sep = NSView()
        sep.wantsLayer = true
        sep.layer?.backgroundColor = NSColor(calibratedWhite: 1, alpha: 0.16).cgColor
        sep.translatesAutoresizingMaskIntoConstraints = false
        sep.widthAnchor.constraint(equalToConstant: 22).isActive = true
        sep.heightAnchor.constraint(equalToConstant: 1).isActive = true
        if let last = stack.arrangedSubviews.last { stack.setCustomSpacing(7, after: last) }
        stack.addArrangedSubview(sep)
        stack.setCustomSpacing(7, after: sep)
    }

    @discardableResult
    func addButton(_ button: ToolbarButton) -> ToolbarButton {
        stack.addArrangedSubview(button)
        return button
    }

    override func mouseDown(with event: NSEvent) { /* swallow so the overlay does not start a selection */ }
}

/// An icon-only rail button. Its name and hotkey are in the tooltip.
final class ToolbarButton: NSView {
    enum Kind {
        case icon
        /// Always filled with the accent: the main action.
        case primary
        /// A color swatch; `isActive` draws the selection ring.
        case swatch(NSColor)
    }

    private let kind: Kind
    private let image: NSImage?
    private let handler: () -> Void
    var isActive = false { didSet { needsDisplay = true } }
    var isEnabled = true { didSet { needsDisplay = true } }
    private var hovered = false { didSet { needsDisplay = true } }
    private var pressed = false { didSet { needsDisplay = true } }
    private var tracking: NSTrackingArea?

    init(kind: Kind = .icon, symbol: String = "", tooltip: String, action: @escaping () -> Void) {
        self.kind = kind
        let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        self.image = symbol.isEmpty ? nil : NSImage(systemSymbolName: symbol, accessibilityDescription: tooltip)?.withSymbolConfiguration(config)
        self.handler = action
        super.init(frame: .zero)
        toolTip = tooltip
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(tooltip)
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 38).isActive = true
        let height: CGFloat
        switch kind {
        case .swatch: height = 30
        case .primary: height = 36
        case .icon: height = 34
        }
        heightAnchor.constraint(equalToConstant: height).isActive = true
    }

    required init?(coder: NSCoder) { fatalError() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false; pressed = false }
    override func mouseDown(with event: NSEvent) { pressed = true }
    override func mouseUp(with event: NSEvent) {
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        pressed = false
        if inside, isEnabled { handler() }
    }

    override func accessibilityPerformPress() -> Bool {
        guard isEnabled else { return false }
        handler()
        return true
    }

    override func draw(_ dirtyRect: NSRect) {
        let plate = NSBezierPath(roundedRect: bounds, xRadius: 7, yRadius: 7)
        var filled = false
        switch kind {
        case .primary:
            Theme.accent.withAlphaComponent(pressed ? 0.8 : 1).setFill()
            plate.fill()
            filled = true
        case .icon:
            if isActive || (pressed && isEnabled) {
                Theme.accent.setFill()
                plate.fill()
                filled = true
            } else if hovered && isEnabled {
                NSColor(calibratedWhite: 1, alpha: 0.12).setFill()
                plate.fill()
            }
        case .swatch(let color):
            if hovered {
                NSColor(calibratedWhite: 1, alpha: 0.12).setFill()
                plate.fill()
            }
            let swatch = CGRect(x: bounds.midX - 9, y: bounds.midY - 9, width: 18, height: 18)
            color.setFill()
            NSBezierPath(roundedRect: swatch, xRadius: 6, yRadius: 6).fill()
            NSColor(calibratedWhite: 1, alpha: 0.35).setStroke()
            NSBezierPath(roundedRect: swatch.insetBy(dx: 0.5, dy: 0.5), xRadius: 5.5, yRadius: 5.5).stroke()
            if isActive {
                let ring = NSBezierPath(roundedRect: swatch.insetBy(dx: -3, dy: -3), xRadius: 9, yRadius: 9)
                ring.lineWidth = 2
                NSColor.white.setStroke()
                ring.stroke()
            }
            return
        }
        guard let image else { return }
        let ink = filled ? Theme.panel : Theme.text
        let tinted = image.tinted(isEnabled ? ink : ink.withAlphaComponent(0.35))
        let size = tinted.size
        let origin = CGPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2)
        tinted.draw(at: origin, from: .zero, operation: .sourceOver, fraction: 1)
    }
}

extension NSImage {
    func tinted(_ color: NSColor) -> NSImage {
        let img = NSImage(size: size, flipped: false) { rect in
            self.draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
        return img
    }
}

/// The one rail on the screen edge: tools, colors, then Undo, Save and Copy.
final class ToolRail: ToolbarStrip {
    var onTool: ((Tool) -> Void)?
    var onColor: ((AnnotationColor) -> Void)?
    var onAction: ((KeyCommand.Action) -> Void)?
    private(set) var toolButtons: [Tool: ToolbarButton] = [:]
    private(set) var colorButtons: [(color: AnnotationColor, button: ToolbarButton)] = []
    private var undoButton: ToolbarButton!

    private static let symbols: [Tool: String] = [
        .pen: "pencil", .line: "line.diagonal", .arrow: "arrow.up.right",
        .rectangle: "rectangle", .marker: "highlighter", .text: "textformat",
    ]
    private static let colorNames: [AnnotationColor: String] = [.red: "Red", .green: "Green", .blue: "Blue"]

    override init() {
        super.init()
        for tool in Tool.allCases {
            let tip = "\(tool.title) (\(String(tool.hotKey).uppercased()))"
            toolButtons[tool] = addButton(ToolbarButton(symbol: ToolRail.symbols[tool] ?? "", tooltip: tip) { [weak self] in self?.onTool?(tool) })
        }
        addSeparator()
        for color in AnnotationColor.palette {
            let tip = ToolRail.colorNames[color] ?? color.hex
            let button = ToolbarButton(kind: .swatch(NSColor(cgColor: color.cgColor) ?? .red), tooltip: tip) { [weak self] in self?.onColor?(color) }
            colorButtons.append((color, addButton(button)))
        }
        addSeparator()
        undoButton = addButton(ToolbarButton(symbol: "arrow.uturn.backward", tooltip: "Undo (⌘Z)") { [weak self] in self?.onAction?(.undo) })
        addButton(ToolbarButton(symbol: "square.and.arrow.down", tooltip: "Save (⌘S)") { [weak self] in self?.onAction?(.saveAs) })
        if let last = stack.arrangedSubviews.last { stack.setCustomSpacing(6, after: last) }
        addButton(ToolbarButton(kind: .primary, symbol: "doc.on.doc", tooltip: "Copy (↵)") { [weak self] in self?.onAction?(.copy) })
    }

    required init?(coder: NSCoder) { fatalError() }

    func setActiveTool(_ tool: Tool?) {
        for (t, b) in toolButtons { b.isActive = (t == tool) }
    }

    func setColor(_ color: AnnotationColor) {
        for entry in colorButtons { entry.button.isActive = (entry.color == color) }
    }

    func setCanUndo(_ can: Bool) { undoButton.isEnabled = can }
}
