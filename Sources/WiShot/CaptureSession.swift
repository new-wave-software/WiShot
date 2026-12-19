import AppKit
import WiShotCore

/// One capture: overlay windows on every screen, the selection, annotations and the actions.
@MainActor
final class CaptureSession: NSObject {
    let settings: Settings
    private let captures: [ScreenCapture]
    private var windows: [OverlayWindow] = []
    private(set) weak var activeView: OverlayView?
    var onFinish: (() -> Void)?
    /// Where `.copy` puts the image; replaced in tests to keep the real clipboard intact.
    var copyImage: (CGImage) -> Void = { Pasteboard.copy(image: $0) }

    var currentTool: Tool? {
        didSet { views.forEach { $0.toolDidChange() } }
    }
    var currentColor: AnnotationColor {
        didSet { settings.lastColor = currentColor; views.forEach { $0.colorDidChange() } }
    }

    private var views: [OverlayView] { windows.compactMap { $0.contentView as? OverlayView } }
    private var finished = false

    init(captures: [ScreenCapture], settings: Settings) {
        self.captures = captures
        self.settings = settings
        self.currentColor = settings.lastColor
        super.init()
    }

    func start() {
        for capture in captures {
            let window = OverlayWindow(capture: capture, session: self)
            windows.append(window)
        }
        NSApp.activate(ignoringOtherApps: true)
        for window in windows { window.orderFrontRegardless() }
        let mouse = NSEvent.mouseLocation
        let under = windows.first { $0.frame.contains(mouse) } ?? windows.first
        under?.makeKeyAndOrderFront(nil)
        under?.makeFirstResponder(under?.contentView)
    }

    // MARK: Selection ownership

    func selectionWillStart(in view: OverlayView) {
        if let active = activeView, active !== view { active.clearSelection() }
        activeView = view
        view.window?.makeKey()
        view.window?.makeFirstResponder(view)
    }

    /// With "copy on click outside" on, a click outside the current selection (on any screen) copies it and
    /// closes the overlay. Returns true when it did, so the view skips its own handling of the click.
    func copyOnClickOutside(in view: OverlayView, at p: CGPoint) -> Bool {
        guard settings.copyOnClickOutside, let active = activeView, let sel = active.selection, sel.width >= 1, sel.height >= 1 else { return false }
        if active === view {
            guard case .outside = SelectionGeometry.hitTest(p, in: sel, tolerance: OverlayView.handleTolerance) else { return false }
        }
        perform(.copy)
        return true
    }

    // MARK: Actions

    func perform(_ action: KeyCommand.Action) {
        switch action {
        case .close: finish()
        case .undo: activeView?.undo()
        case .redo: activeView?.redo()
        case .maximize:
            if let view = activeView ?? views.first { selectionWillStart(in: view); view.maximizeSelection() }
        case .nudge(let dir, let resize, let step): activeView?.nudgeSelection(dir, resize: resize, step: step)
        case .tool(let tool):
            if let view = activeView, view.selection != nil { view.selectTool(tool) }
        case .confirm: perform(.copy)
        case .copy: withImage { image in self.copyImage(image); self.finish() }
        case .saveAs: withImage { self.saveAs($0) }
        case .quickSave: withImage { self.quickSave($0) }
        }
    }

    /// Composes the current selection and closes the overlay.
    private func withImage(_ body: @escaping (CGImage) -> Void) {
        guard let view = activeView, let image = view.composeImage() else { NSSound.beep(); return }
        hideOverlays()
        body(image)
    }

    private func saveAs(_ image: CGImage) {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = FileNaming.screenshotName()
        panel.directoryURL = settings.lastSaveDirectory ?? FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
        panel.canCreateDirectories = true
        let response = panel.runModal()
        if response == .OK, let url = panel.url {
            write(image, to: url)
            settings.lastSaveDirectory = url.deletingLastPathComponent()
        }
        finish()
    }

    private func quickSave(_ image: CGImage) {
        let dir = settings.lastSaveDirectory ?? FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first!
        let url = dir.appendingPathComponent(FileNaming.screenshotName())
        // Close the overlay right away; encode and write the PNG off the main thread.
        finish()
        Task.detached(priority: .userInitiated) {
            do {
                try ImageComposer.pngData(image).write(to: url, options: .atomic)
                await MainActor.run {
                    HUDPanel.shared.showMessage(title: "Saved", detail: url.lastPathComponent, buttonTitle: "Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    }
                }
            } catch {
                await MainActor.run {
                    NSApp.activate(ignoringOtherApps: true)
                    NSAlert(error: error).runModal()
                }
            }
        }
    }

    @discardableResult
    private func write(_ image: CGImage, to url: URL) -> Bool {
        do {
            try ImageComposer.pngData(image).write(to: url, options: .atomic)
            return true
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
            return false
        }
    }

    // MARK: Teardown

    private func hideOverlays() {
        for w in windows { w.orderOut(nil) }
    }

    func finish() {
        guard !finished else { return }
        finished = true
        hideOverlays()
        for w in windows { (w.contentView as? OverlayView)?.tearDown() }
        windows.removeAll()
        if NSApp.windows.allSatisfy({ !$0.isVisible || $0 is HUDPanel }) { NSApp.deactivate() }
        onFinish?()
    }
}
