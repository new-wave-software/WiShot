import AppKit

/// Borderless window covering one screen, hosting the capture overlay.
final class OverlayWindow: NSWindow {
    init(capture: ScreenCapture, session: CaptureSession) {
        super.init(contentRect: capture.screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        level = .screenSaver
        isOpaque = true
        backgroundColor = .black
        hasShadow = false
        ignoresMouseEvents = false
        acceptsMouseMovedEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isReleasedWhenClosed = false
        animationBehavior = .none
        let view = OverlayView(frame: NSRect(origin: .zero, size: capture.screen.frame.size), capture: capture, session: session)
        contentView = view
        setFrame(capture.screen.frame, display: true)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
