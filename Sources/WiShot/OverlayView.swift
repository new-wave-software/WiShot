import AppKit
import WiShotCore

/// The capture overlay for one screen: frozen screenshot, dim, selection, annotations and toolbars.
final class OverlayView: NSView, NSTextFieldDelegate {
    private enum Drag {
        case none
        case selecting(start: CGPoint)
        case moving(last: CGPoint)
        case resizing(SelectionGeometry.Handle, last: CGPoint)
        case drawing
    }

    private let capture: ScreenCapture
    private weak var session: CaptureSession?
    private let frozen: NSImage
    private(set) var selection: CGRect?
    private var document = AnnotationDocument()
    private var currentShape: Shape?
    private var drag: Drag = .none
    private var mouse: CGPoint = .zero
    private var textEditor: TextEditor?

    private let rail: ToolRail
    private var trackingArea: NSTrackingArea?

    static let handleTolerance: CGFloat = 6
    private static let dim = NSColor(white: 0, alpha: 0.55)

    init(frame: NSRect, capture: ScreenCapture, session: CaptureSession) {
        self.capture = capture
        self.session = session
        self.frozen = NSImage(cgImage: capture.image, size: frame.size)
        self.rail = ToolRail()
        super.init(frame: frame)
        wantsLayer = false
        rail.isHidden = true
        addSubview(rail)
        rail.onTool = { [weak self] tool in self?.selectTool(tool) }
        rail.onColor = { [weak self] color in self?.session?.currentColor = color }
        rail.onAction = { [weak self] action in self?.session?.perform(action) }
        rail.setColor(session.currentColor)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var acceptsFirstResponder: Bool { true }
    override var isOpaque: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseMoved, .activeAlways, .cursorUpdate, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        trackingArea = area
    }

    func tearDown() {
        commitTextEditor()
        rail.removeFromSuperview()
    }

    // MARK: State changes from the session

    func toolDidChange() {
        rail.setActiveTool(session?.currentTool)
        window?.invalidateCursorRects(for: self)
        needsDisplay = true
    }

    func colorDidChange() {
        if let color = session?.currentColor {
            rail.setColor(color)
            textEditor?.textColor = NSColor(cgColor: color.cgColor)
        }
    }

    func selectTool(_ tool: Tool?) {
        commitTextEditor()
        session?.currentTool = (session?.currentTool == tool) ? nil : tool
    }

    func clearSelection() {
        commitTextEditor()
        selection = nil
        document.clear()
        currentShape = nil
        updateToolbars()
        needsDisplay = true
    }

    func maximizeSelection() {
        commitTextEditor()
        selection = SelectionGeometry.maximize(in: bounds)
        updateToolbars()
        needsDisplay = true
    }

    func nudgeSelection(_ direction: SelectionGeometry.Direction, resize: Bool, step: CGFloat) {
        guard let sel = selection else { return }
        selection = SelectionGeometry.nudge(sel, direction: direction, resize: resize, step: step, in: bounds)
        updateToolbars()
        needsDisplay = true
    }

    func undo() {
        commitTextEditor()
        if document.undo() { needsDisplay = true } else { NSSound.beep() }
        rail.setCanUndo(document.canUndo)
    }

    func redo() {
        if document.redo() { needsDisplay = true }
        rail.setCanUndo(document.canUndo)
    }

    // MARK: Output

    var backingScale: CGFloat { CGFloat(capture.image.width) / bounds.width }

    func composeImage() -> CGImage? {
        commitTextEditor()
        guard let sel = selection, sel.width >= 1, sel.height >= 1 else { return nil }
        return try? ImageComposer.compose(screenshot: capture.image, selection: sel, document: document, viewSize: bounds.size, scale: backingScale)
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.interpolationQuality = .none
        ctx.draw(capture.image, in: bounds)

        if let sel = selection {
            // Dim everything outside the selection.
            let path = NSBezierPath(rect: bounds)
            path.appendRect(sel)
            path.windingRule = .evenOdd
            OverlayView.dim.setFill()
            path.fill()

            // Annotations, clipped to the selection.
            ctx.saveGState()
            ctx.clip(to: sel)
            AnnotationRenderer.draw(document, in: ctx)
            if let shape = currentShape { AnnotationRenderer.draw(shape, in: ctx) }
            ctx.restoreGState()

            drawSelectionChrome(sel, in: ctx)
        } else {
            OverlayView.dim.setFill()
            bounds.fill()
            drawCrosshair(in: ctx)
            drawHint()
        }
    }

    private func drawSelectionChrome(_ sel: CGRect, in ctx: CGContext) {
        // Thin accent border over a dark hairline so it reads on any background.
        let border = sel.insetBy(dx: -0.5, dy: -0.5)
        ctx.setLineWidth(1)
        ctx.setStrokeColor(CGColor(gray: 0, alpha: 0.6))
        ctx.stroke(border.insetBy(dx: -1, dy: -1))
        ctx.setStrokeColor(Theme.accent.cgColor)
        ctx.stroke(border)

        // Handles (only when no drawing tool is active).
        if session?.currentTool == nil {
            for h in SelectionGeometry.Handle.allCases {
                let p = h.point(in: sel)
                let r = CGRect(x: p.x - 3.5, y: p.y - 3.5, width: 7, height: 7)
                ctx.setFillColor(Theme.accent.cgColor)
                ctx.fill(r)
                ctx.setStrokeColor(Theme.panel.cgColor)
                ctx.stroke(r)
            }
        }

        // Size label at the top-left (inside when there is no room above).
        let text = "\(Int(sel.width.rounded())) × \(Int(sel.height.rounded()))"
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold), .foregroundColor: Theme.text]
        let size = (text as NSString).size(withAttributes: attrs)
        var labelRect = CGRect(x: sel.minX, y: sel.maxY + 6, width: size.width + 16, height: size.height + 8)
        if labelRect.maxY > bounds.maxY { labelRect.origin.y = sel.maxY - labelRect.height - 6 }
        if labelRect.maxX > bounds.maxX { labelRect.origin.x = bounds.maxX - labelRect.width }
        let bg = NSBezierPath(roundedRect: labelRect, xRadius: 6, yRadius: 6)
        Theme.panel.setFill()
        bg.fill()
        (text as NSString).draw(at: CGPoint(x: labelRect.minX + 8, y: labelRect.minY + 4), withAttributes: attrs)
    }

    private func drawCrosshair(in ctx: CGContext) {
        guard bounds.contains(mouse) else { return }
        ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.35))
        ctx.setLineWidth(1)
        ctx.move(to: CGPoint(x: mouse.x + 0.5, y: bounds.minY)); ctx.addLine(to: CGPoint(x: mouse.x + 0.5, y: bounds.maxY))
        ctx.move(to: CGPoint(x: bounds.minX, y: mouse.y + 0.5)); ctx.addLine(to: CGPoint(x: bounds.maxX, y: mouse.y + 0.5))
        ctx.strokePath()
        // Cursor coordinates, shown near the pointer.
        let text = "\(Int(mouse.x)), \(Int(bounds.height - mouse.y))"
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular), .foregroundColor: NSColor(white: 1, alpha: 0.8)]
        (text as NSString).draw(at: CGPoint(x: mouse.x + 8, y: mouse.y + 8), withAttributes: attrs)
    }

    private func crosshairRects(at p: CGPoint) -> [CGRect] {
        [
            CGRect(x: p.x - 1, y: bounds.minY, width: 3, height: bounds.height),
            CGRect(x: bounds.minX, y: p.y - 1, width: bounds.width, height: 3),
            CGRect(x: p.x + 6, y: p.y + 6, width: 120, height: 20),
        ]
    }

    private func drawHint() {
        let hotkey = session?.settings.hotKey.displayString ?? ""
        let text = "Select an area to capture  ·  Esc to cancel  ·  ⌘A for the whole screen"
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15, weight: .medium), .foregroundColor: NSColor(white: 1, alpha: 0.9)]
        let size = (text as NSString).size(withAttributes: attrs)
        let rect = CGRect(x: bounds.midX - size.width / 2 - 16, y: bounds.midY - size.height / 2 - 8, width: size.width + 32, height: size.height + 16)
        let bg = NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10)
        Theme.panel.withAlphaComponent(0.9).setFill()
        bg.fill()
        (text as NSString).draw(at: CGPoint(x: rect.minX + 16, y: rect.minY + 8), withAttributes: attrs)
        _ = hotkey
    }

    // MARK: Toolbars

    private func updateToolbars() {
        guard let sel = selection, sel.width >= 1, sel.height >= 1, !isDragging else {
            rail.isHidden = true
            return
        }
        rail.frame = ToolbarLayout.rail(selection: sel, screen: bounds, size: rail.fittingSize, gap: 8)
        rail.isHidden = false
        rail.setCanUndo(document.canUndo)
    }

    private var isDragging: Bool {
        switch drag {
        case .none, .drawing: return false
        default: return true
        }
    }

    // MARK: Mouse

    private func location(_ event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }

    override func mouseMoved(with event: NSEvent) {
        let previous = mouse
        mouse = location(event)
        if selection == nil {
            // Repaint only the crosshair lines and coordinate label, not the whole frozen screen.
            for r in crosshairRects(at: previous) + crosshairRects(at: mouse) { setNeedsDisplay(r) }
        }
        updateCursor(at: mouse)
    }

    override func cursorUpdate(with event: NSEvent) { updateCursor(at: location(event)) }

    private func updateCursor(at p: CGPoint) {
        guard let sel = selection else { NSCursor.crosshair.set(); return }
        switch SelectionGeometry.hitTest(p, in: sel, tolerance: OverlayView.handleTolerance) {
        case .handle(let h):
            switch h {
            case .left, .right: NSCursor.resizeLeftRight.set()
            case .top, .bottom: NSCursor.resizeUpDown.set()
            default: NSCursor.crosshair.set()
            }
        case .inside:
            if session?.currentTool == .text { NSCursor.iBeam.set() }
            else if session?.currentTool != nil { NSCursor.crosshair.set() }
            else { NSCursor.openHand.set() }
        case .outside: NSCursor.crosshair.set()
        }
    }

    override func mouseDown(with event: NSEvent) {
        let p = location(event)
        mouse = p
        if session?.copyOnClickOutside(in: self, at: p) == true { return }
        if textEditor != nil { commitTextEditor() }
        window?.makeFirstResponder(self)

        if let sel = selection {
            switch SelectionGeometry.hitTest(p, in: sel, tolerance: OverlayView.handleTolerance) {
            case .handle(let h):
                drag = .resizing(h, last: p)
            case .inside:
                if let tool = session?.currentTool {
                    beginShape(tool, at: p)
                } else {
                    drag = .moving(last: p)
                    NSCursor.closedHand.set()
                }
            case .outside:
                startNewSelection(at: p)
            }
        } else {
            startNewSelection(at: p)
        }
        updateToolbars()
        needsDisplay = true
    }

    private func startNewSelection(at p: CGPoint) {
        session?.selectionWillStart(in: self)
        document.clear()
        selection = CGRect(origin: p, size: .zero)
        drag = .selecting(start: p)
    }

    private func beginShape(_ tool: Tool, at p: CGPoint) {
        guard let session else { return }
        if tool == .text {
            showTextEditor(at: p)
            return
        }
        currentShape = Shape(tool: tool, points: [p], color: session.currentColor)
        drag = .drawing
    }

    override func mouseDragged(with event: NSEvent) {
        let p = location(event)
        mouse = p
        switch drag {
        case .selecting(let start):
            selection = SelectionGeometry.rect(from: start, to: p, in: bounds)
        case .moving(let last):
            if let sel = selection { selection = SelectionGeometry.move(sel, by: CGVector(dx: p.x - last.x, dy: p.y - last.y), in: bounds) }
            drag = .moving(last: p)
        case .resizing(let h, let last):
            if let sel = selection { selection = SelectionGeometry.resize(sel, handle: h, by: CGVector(dx: p.x - last.x, dy: p.y - last.y), in: bounds) }
            drag = .resizing(h, last: p)
        case .drawing:
            guard var shape = currentShape else { return }
            if shape.tool == .pen || shape.tool == .marker { shape.points.append(p) }
            else if shape.points.count == 1 { shape.points.append(p) }
            else { shape.points[shape.points.count - 1] = p }
            if event.modifierFlags.contains(.shift), shape.tool == .line || shape.tool == .arrow, let a = shape.points.first {
                // Constrain to 45° steps.
                let dx = p.x - a.x, dy = p.y - a.y
                let angle = (atan2(dy, dx) / (.pi / 4)).rounded() * (.pi / 4)
                let len = hypot(dx, dy)
                shape.points[shape.points.count - 1] = CGPoint(x: a.x + cos(angle) * len, y: a.y + sin(angle) * len)
            }
            currentShape = shape
        case .none:
            return
        }
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        let p = location(event)
        switch drag {
        case .selecting:
            if let sel = selection, sel.width < 2 || sel.height < 2 {
                // A plain click: nothing selected yet.
                selection = nil
            }
        case .drawing:
            if var shape = currentShape {
                if shape.points.count == 1, shape.tool != .pen, shape.tool != .marker { shape.points.append(p) }
                if shape.tool == .pen || shape.tool == .marker || shape.rect.width + shape.rect.height > 2 {
                    document.add(shape)
                }
            }
            currentShape = nil
        case .moving:
            NSCursor.openHand.set()
        default:
            break
        }
        drag = .none
        updateToolbars()
        updateCursor(at: p)
        needsDisplay = true
    }

    override func rightMouseDown(with event: NSEvent) {
        // Right click cancels the active tool, or closes when nothing is selected.
        if session?.currentTool != nil { session?.currentTool = nil }
        else if selection == nil { session?.perform(.close) }
    }

    override func scrollWheel(with event: NSEvent) {
        guard let editor = textEditor else { return }
        let delta = event.scrollingDeltaY > 0 ? 1 : (event.scrollingDeltaY < 0 ? -1 : 0)
        editor.fontSize = min(96, max(8, editor.fontSize + CGFloat(delta)))
    }

    // MARK: Keyboard

    override func keyDown(with event: NSEvent) {
        if let action = KeyCommand.action(for: OverlayView.input(from: event)) {
            session?.perform(action)
        } else {
            super.keyDown(with: event)
        }
    }

    static func input(from event: NSEvent) -> KeyCommand.Input {
        var mods = KeyModifiers()
        if event.modifierFlags.contains(.command) { mods.insert(.command) }
        if event.modifierFlags.contains(.shift) { mods.insert(.shift) }
        if event.modifierFlags.contains(.option) { mods.insert(.option) }
        if event.modifierFlags.contains(.control) { mods.insert(.control) }
        let key: KeyCommand.Key
        switch event.keyCode {
        case 53: key = .escape
        case 36, 76: key = .return
        case 123: key = .arrow(.left)
        case 124: key = .arrow(.right)
        case 125: key = .arrow(.down)
        case 126: key = .arrow(.up)
        default:
            key = .character((event.charactersIgnoringModifiers ?? "").first ?? " ")
        }
        return KeyCommand.Input(key: key, modifiers: mods)
    }

    // MARK: Text tool

    private func showTextEditor(at p: CGPoint) {
        guard let session else { return }
        let editor = TextEditor(fontSize: 18, color: NSColor(cgColor: session.currentColor.cgColor) ?? .red)
        editor.delegate = self
        editor.onCancel = { [weak self] in self?.cancelTextEditor() }
        editor.onCommit = { [weak self] in self?.commitTextEditor() }
        editor.topLeft = p
        addSubview(editor)
        textEditor = editor
        window?.makeFirstResponder(editor)
    }

    func controlTextDidChange(_ obj: Notification) { textEditor?.fitToContent() }

    private func commitTextEditor() {
        guard let editor = textEditor, let session else { return }
        textEditor = nil
        let text = editor.stringValue
        if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            document.add(Shape(tool: .text, points: [editor.topLeft], color: session.currentColor, text: text, fontSize: editor.fontSize))
        }
        editor.removeFromSuperview()
        rail.setCanUndo(document.canUndo)
        needsDisplay = true
    }

    private func cancelTextEditor() {
        textEditor?.removeFromSuperview()
        textEditor = nil
        window?.makeFirstResponder(self)
    }
}

/// Inline text field used by the Text tool. Return commits, Esc cancels, Option+Return inserts a newline.
final class TextEditor: NSTextField, NSTextViewDelegate {
    var onCommit: (() -> Void)?
    var onCancel: (() -> Void)?
    var topLeft: CGPoint = .zero { didSet { fitToContent() } }
    var fontSize: CGFloat { didSet { font = TextEditor.font(size: fontSize); fitToContent() } }

    static func font(size: CGFloat) -> NSFont { NSFont(name: "HelveticaNeue-Bold", size: size) ?? NSFont.boldSystemFont(ofSize: size) }

    init(fontSize: CGFloat, color: NSColor) {
        self.fontSize = fontSize
        super.init(frame: .zero)
        isBordered = false
        drawsBackground = true
        backgroundColor = NSColor(white: 1, alpha: 0.12)
        focusRingType = .none
        font = TextEditor.font(size: fontSize)
        textColor = color
        placeholderString = "Type text"
        usesSingleLineMode = false
        cell?.wraps = false
        cell?.isScrollable = true
        lineBreakMode = .byClipping
        maximumNumberOfLines = 0
    }

    required init?(coder: NSCoder) { fatalError() }

    func fitToContent() {
        let text = stringValue.isEmpty ? (placeholderString ?? "") : stringValue
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        let lineHeight = AnnotationRenderer.textSize("Hg", fontSize: fontSize).height
        let width = (lines.map { AnnotationRenderer.textSize(String($0), fontSize: fontSize).width }.max() ?? 20) + 16
        let height = lineHeight * CGFloat(max(1, lines.count)) + 6
        frame = NSRect(x: topLeft.x, y: topLeft.y - height, width: max(40, width), height: height)
    }

    override func textShouldEndEditing(_ textObject: NSText) -> Bool { true }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.keyCode == 53 { onCancel?(); return true }
        return super.performKeyEquivalent(with: event)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        switch commandSelector {
        case #selector(NSResponder.insertNewline(_:)):
            onCommit?(); return true
        case #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)):
            textView.insertText("\n", replacementRange: textView.selectedRange()); return true
        case #selector(NSResponder.cancelOperation(_:)):
            onCancel?(); return true
        default:
            return false
        }
    }
}
