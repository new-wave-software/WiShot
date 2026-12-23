import AppKit
import WiShotCore

/// Watches modifier changes and calls `handler` on a lone tap of the right Command key.
/// Flags-changed monitors and the event-source idle timers need no Accessibility or Input Monitoring permission,
/// and nothing is remapped: right ⌘ keeps working as a modifier.
@MainActor
final class RightCommandMonitor {
    var handler: (() -> Void)?
    private var detector = RightCommandTapDetector()
    private var monitors: [Any] = []

    var isEnabled = false {
        didSet { if isEnabled != oldValue { isEnabled ? start() : stop() } }
    }

    private func start() {
        // Global sees other apps' events, local sees WiShot's own (Preferences, the overlay).
        if let global = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
        }) { monitors.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged, handler: { [weak self] event in
            self?.handle(event)
            return event
        }) { monitors.append(local) }
    }

    private func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        detector = RightCommandTapDetector()
    }

    private func handle(_ event: NSEvent) {
        let tapped = detector.handle(keyCode: event.keyCode, flags: event.modifierFlags.rawValue, time: event.timestamp,
                                     otherInputWithin: Self.otherInput(within:))
        if tapped { handler?() }
    }

    /// True when a key or mouse button went down in the last `seconds`, so ⌘C or ⌘-click is not taken for a tap.
    private static func otherInput(within seconds: TimeInterval) -> Bool {
        let types: [CGEventType] = [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
        return types.contains { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) <= seconds }
    }
}
