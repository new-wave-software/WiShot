import AppKit
import CoreGraphics
import ScreenCaptureKit

struct ScreenCapture {
    let screen: NSScreen
    let image: CGImage
}

enum ScreenGrabberError: LocalizedError {
    case noDisplays
    var errorDescription: String? { "No displays could be captured." }
}

enum ScreenGrabber {
    static func displayID(of screen: NSScreen) -> CGDirectDisplayID? {
        screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }

    /// Returns true when Screen Recording is granted; otherwise triggers the system prompt and returns false.
    static func ensurePermission() -> Bool {
        if CGPreflightScreenCaptureAccess() { return true }
        return CGRequestScreenCaptureAccess()
    }

    /// SCShareableContent enumerates every window on the system and is by far the slowest step of a capture,
    /// while all we need from it are the displays. Cache them and refresh only when the screen setup changes.
    @MainActor private static var cachedDisplays: [CGDirectDisplayID: SCDisplay]?
    @MainActor private static var screenObserver: NSObjectProtocol?

    /// Fetches the display list ahead of the first capture so the hotkey responds immediately.
    @MainActor
    static func warmUp() {
        if screenObserver == nil {
            screenObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
            ) { _ in
                MainActor.assumeIsolated {
                    cachedDisplays = nil
                    warmUp()
                }
            }
        }
        guard CGPreflightScreenCaptureAccess() else { return }
        Task { @MainActor in _ = await displays() }
    }

    @MainActor
    private static func displays() async -> [CGDirectDisplayID: SCDisplay] {
        if let cachedDisplays { return cachedDisplays }
        guard let content = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true) else { return [:] }
        let map = Dictionary(content.displays.map { ($0.displayID, $0) }, uniquingKeysWith: { a, _ in a })
        cachedDisplays = map
        return map
    }

    /// The screen containing the mouse pointer, or the main screen if none does.
    @MainActor
    static func screenUnderCursor() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens.first
    }

    /// Freezes the given screens (every screen by default) in parallel. Uses ScreenCaptureKit, falling back to CoreGraphics.
    @MainActor
    static func captureScreens(_ screens: [NSScreen] = NSScreen.screens) async throws -> [ScreenCapture] {
        let displays = await displays()
        let targets: [(index: Int, screen: NSScreen, id: CGDirectDisplayID, width: Int, height: Int)] =
            screens.enumerated().compactMap { i, screen in
                guard let id = displayID(of: screen) else { return nil }
                return (i, screen, id, Int(screen.frame.width * screen.backingScaleFactor), Int(screen.frame.height * screen.backingScaleFactor))
            }

        var images: [Int: CGImage] = [:]
        var staleCache = false
        await withTaskGroup(of: (Int, CGImage?, Bool).self) { group in
            for t in targets {
                let display = displays[t.id]
                group.addTask {
                    var image: CGImage?
                    if let display {
                        let config = SCStreamConfiguration()
                        config.width = t.width
                        config.height = t.height
                        config.showsCursor = false
                        config.captureResolution = .best
                        let filter = SCContentFilter(display: display, excludingWindows: [])
                        image = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
                    }
                    let fellBack = image == nil
                    if fellBack { image = CGDisplayCreateImage(t.id) }
                    return (t.index, image, fellBack)
                }
            }
            for await (index, image, fellBack) in group {
                images[index] = image
                if fellBack { staleCache = true }
            }
        }

        var result: [ScreenCapture] = []
        for t in targets {
            if let image = images[t.index] { result.append(ScreenCapture(screen: t.screen, image: image)) }
        }
        // A missing or failing cached display means the setup changed without a notification; refetch next time.
        if staleCache { cachedDisplays = nil }
        if result.isEmpty { throw ScreenGrabberError.noDisplays }
        return result
    }
}
