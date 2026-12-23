import AppKit
import WiShotCore
import ServiceManagement
import SwiftUI

@MainActor
final class PreferencesWindowController {
    private let window: NSWindow

    init(settings: WiShotCore.Settings, onHotKeyChange: @escaping () -> Void) {
        let view = PreferencesView(model: PreferencesModel(settings: settings, onHotKeyChange: onHotKeyChange))
        let host = NSHostingController(rootView: view)
        host.sizingOptions = [.preferredContentSize]
        window = NSWindow(contentViewController: host)
        // Chrome-less graphite panel, like the overlay's rail: the content runs under a transparent title bar.
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.title = "WiShot Preferences"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = Theme.panel
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.center()
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}

@MainActor
final class PreferencesModel: ObservableObject {
    private let settings: WiShotCore.Settings
    private let onHotKeyChange: () -> Void

    @Published var hotKey: HotKeyCombo { didSet { settings.hotKey = hotKey; onHotKeyChange() } }
    @Published var useRightOption: Bool { didSet { if useRightOption != oldValue { applyRightOption() } } }
    @Published var remapError: String?
    @Published var rightCommandTap: Bool { didSet { settings.rightCommandTap = rightCommandTap; onHotKeyChange() } }
    @Published var copyOnClickOutside: Bool { didSet { settings.copyOnClickOutside = copyOnClickOutside } }
    @Published var captureCursorScreenOnly: Bool { didSet { settings.captureCursorScreenOnly = captureCursorScreenOnly } }
    @Published var saveDirectory: URL? { didSet { settings.lastSaveDirectory = saveDirectory } }
    @Published var launchAtLogin: Bool { didSet { applyLaunchAtLogin() } }
    @Published var launchError: String?

    init(settings: WiShotCore.Settings, onHotKeyChange: @escaping () -> Void) {
        self.settings = settings
        self.onHotKeyChange = onHotKeyChange
        hotKey = settings.hotKey
        useRightOption = settings.rightOptionRemap
        rightCommandTap = settings.rightCommandTap
        copyOnClickOutside = settings.copyOnClickOutside
        captureCursorScreenOnly = settings.captureCursorScreenOnly
        saveDirectory = settings.lastSaveDirectory
        if #available(macOS 13, *) { launchAtLogin = SMAppService.mainApp.status == .enabled } else { launchAtLogin = false }
    }

    private func applyRightOption() {
        do {
            if useRightOption {
                try KeyRemapService.enable()
                settings.rightOptionRemap = true
                hotKey = .rightOption
            } else {
                try KeyRemapService.disable()
                settings.rightOptionRemap = false
                if hotKey == .rightOption { hotKey = .default }
            }
            remapError = nil
            onHotKeyChange()
        } catch {
            remapError = error.localizedDescription
            useRightOption = settings.rightOptionRemap
        rightCommandTap = settings.rightCommandTap
        }
    }

    /// The hotkey split into keycaps; the remapped key is named, not shown as F13.
    var hotKeyParts: [String] {
        if useRightOption && hotKey == .rightOption { return ["Right ⌥"] }
        var parts: [String] = []
        if hotKey.modifiers.contains(.control) { parts.append("⌃") }
        if hotKey.modifiers.contains(.option) { parts.append("⌥") }
        if hotKey.modifiers.contains(.shift) { parts.append("⇧") }
        if hotKey.modifiers.contains(.command) { parts.append("⌘") }
        return parts + [HotKeyCombo.keyName(for: hotKey.keyCode)]
    }

    var saveDirectoryDisplay: String {
        saveDirectory.map { ($0.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath } ?? "~/Desktop"
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        if panel.runModal() == .OK { saveDirectory = panel.url }
    }

    private func applyLaunchAtLogin() {
        guard #available(macOS 13, *) else { return }
        do {
            if launchAtLogin { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            launchError = nil
        } catch {
            launchError = "Launch at login needs the bundled WiShot.app (\(error.localizedDescription))"
        }
    }
}

/// Click, then press the new shortcut. Esc cancels, Delete resets to the default.
struct HotKeyRecorder: NSViewRepresentable {
    @Binding var combo: HotKeyCombo
    /// The keycaps shown while it is not recording.
    var keys: [String]
    var isEnabled = true

    func makeNSView(context: Context) -> RecorderView {
        let v = RecorderView()
        v.onChange = { combo = $0 }
        update(v)
        return v
    }

    func updateNSView(_ nsView: RecorderView, context: Context) { update(nsView) }

    private func update(_ v: RecorderView) {
        v.combo = combo
        v.keys = keys
        v.isEnabled = isEnabled
    }

    /// A dark well holding the hotkey as keycaps; it turns yellow and asks for a shortcut while it listens.
    final class RecorderView: NSView {
        var combo: HotKeyCombo = .default
        var keys: [String] = [] { didSet { if keys != oldValue { contentChanged() } } }
        var isEnabled = true { didSet { if !isEnabled { recording = false }; needsDisplay = true } }
        var onChange: ((HotKeyCombo) -> Void)?
        private(set) var recording = false { didSet { if recording != oldValue { contentChanged() } } }

        private static let height: CGFloat = 30
        private static let capHeight: CGFloat = 20
        private static let inset: CGFloat = 5
        private static let gap: CGFloat = 4

        private func label(_ string: String, _ color: NSColor) -> NSAttributedString {
            NSAttributedString(string: string, attributes: [.font: NSFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: color])
        }

        private func capWidth(_ key: String) -> CGFloat {
            max(Self.capHeight, ceil(label(key, .white).size().width) + 10)
        }

        private func contentChanged() {
            invalidateIntrinsicContentSize()
            needsDisplay = true
        }

        override var intrinsicContentSize: NSSize {
            let width = recording
                ? ceil(label("Press shortcut…", .white).size().width) + 20
                : keys.map(capWidth).reduce(0, +) + Self.gap * CGFloat(max(0, keys.count - 1)) + Self.inset * 2
            return NSSize(width: width, height: Self.height)
        }
        private var hovered = false { didSet { needsDisplay = true } }
        private var tracking: NSTrackingArea?

        init() {
            super.init(frame: .zero)
            setAccessibilityElement(true)
            setAccessibilityRole(.button)
        }

        required init?(coder: NSCoder) { fatalError() }

        override var acceptsFirstResponder: Bool { isEnabled }
        override var mouseDownCanMoveWindow: Bool { false }
        override func accessibilityValue() -> Any? { recording ? "Press shortcut" : keys.joined(separator: " ") }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let tracking { removeTrackingArea(tracking) }
            let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
            addTrackingArea(t)
            tracking = t
        }

        override func mouseEntered(with event: NSEvent) { hovered = true }
        override func mouseExited(with event: NSEvent) { hovered = false }
        override func mouseDown(with event: NSEvent) { toggle() }

        override func accessibilityPerformPress() -> Bool {
            toggle()
            return isEnabled
        }

        private func toggle() {
            guard isEnabled else { return }
            recording.toggle()
            if recording { window?.makeFirstResponder(self) }
        }

        override func resignFirstResponder() -> Bool {
            recording = false
            return super.resignFirstResponder()
        }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard recording else { return super.performKeyEquivalent(with: event) }
            handle(event)
            return true
        }

        override func keyDown(with event: NSEvent) {
            guard recording else { super.keyDown(with: event); return }
            handle(event)
        }

        private func handle(_ event: NSEvent) {
            if event.keyCode == 53 { recording = false; return }
            if event.keyCode == 51 { combo = .default; onChange?(combo); recording = false; return }
            var mods = KeyModifiers()
            if event.modifierFlags.contains(.command) { mods.insert(.command) }
            if event.modifierFlags.contains(.shift) { mods.insert(.shift) }
            if event.modifierFlags.contains(.option) { mods.insert(.option) }
            if event.modifierFlags.contains(.control) { mods.insert(.control) }
            let isFunctionKey = (96...122).contains(event.keyCode) || [64, 79, 80].contains(event.keyCode) // F1–F16, F17–F19
            guard !mods.isEmpty || isFunctionKey else { NSSound.beep(); return }
            combo = HotKeyCombo(keyCode: UInt32(event.keyCode), modifiers: mods)
            onChange?(combo)
            recording = false
        }

        override func draw(_ dirtyRect: NSRect) {
            let dim: CGFloat = isEnabled ? 1 : 0.45
            let plate = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 8, yRadius: 8)
            let well = hovered && isEnabled ? NSColor(calibratedWhite: 1, alpha: 0.06) : NSColor(calibratedWhite: 0, alpha: 0.2)
            (recording ? Theme.accent.withAlphaComponent(0.12) : well).setFill()
            plate.fill()
            (recording ? Theme.accent : NSColor(calibratedWhite: 1, alpha: 0.16 * dim)).setStroke()
            plate.lineWidth = recording ? 1.5 : 1
            plate.stroke()

            if recording {
                let text = label("Press shortcut…", Theme.accent)
                let size = text.size()
                text.draw(at: CGPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2))
                return
            }
            var x = Self.inset
            for key in keys {
                let cap = CGRect(x: x, y: bounds.midY - Self.capHeight / 2, width: capWidth(key), height: Self.capHeight)
                NSColor(calibratedWhite: 1, alpha: 0.14 * dim).setFill()
                NSBezierPath(roundedRect: cap, xRadius: 5, yRadius: 5).fill()
                let text = label(key, Theme.text.withAlphaComponent(dim))
                let size = text.size()
                text.draw(at: CGPoint(x: cap.midX - size.width / 2, y: cap.midY - size.height / 2))
                x = cap.maxX + Self.gap
            }
        }
    }
}
