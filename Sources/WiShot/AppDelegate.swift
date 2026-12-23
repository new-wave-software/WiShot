import AppKit
import WiShotCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let hotKeys = HotKeyManager()
    private let rightCommand = RightCommandMonitor()
    private let settings = Settings.shared
    private var session: CaptureSession?
    private var preferences: PreferencesWindowController?
    private var takeItem: NSMenuItem!
    private var aboutPanel: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        hotKeys.handler = { [weak self] in self?.takeScreenshot() }
        rightCommand.handler = { [weak self] in self?.takeScreenshot() }
        registerHotKey()
        reapplyKeyRemapIfNeeded()
        ScreenGrabber.warmUp()
        DispatchQueue.main.async { [weak self] in self?.introduceRightCommandTapIfNeeded() }
    }

    /// Once, on first launch: tell the user a tap on right ⌘ takes a screenshot, since it is on by default.
    private func introduceRightCommandTapIfNeeded() {
        guard !settings.rightCommandTapIntroduced else { return }
        settings.rightCommandTapIntroduced = true
        guard settings.rightCommandTap else { return }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Tap right ⌘ to take a screenshot"
        alert.informativeText = """
            A quick tap on the right Command key, on its own, starts a capture. It still works as Command \
            in shortcuts like ⌘C. \(settings.hotKeyDisplayName) works too.

            You can turn this off in Preferences.
            """
        alert.addButton(withTitle: "Got It")
        alert.addButton(withTitle: "Open Preferences")
        if alert.runModal() == .alertSecondButtonReturn { showPreferences() }
    }

    /// hidutil mappings do not survive a reboot; the LaunchAgent normally restores them, this is the belt to its braces.
    private func reapplyKeyRemapIfNeeded() {
        guard settings.rightOptionRemap else { return }
        Task.detached(priority: .utility) {
            if !KeyRemapService.isActive() { try? KeyRemapService.enable() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeys.unregister()
    }

    /// `open wishot://capture` starts a capture; `wishot://preferences` opens Preferences.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            switch url.host ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")) {
            case "capture": takeScreenshot()
            case "preferences": showPreferences()
            default: break
            }
        }
    }

    // MARK: Status item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "WiShot")
            image?.isTemplate = true
            button.image = image
        }
        let menu = NSMenu()
        takeItem = NSMenuItem(title: "Take Screenshot", action: #selector(takeScreenshotAction), keyEquivalent: "")
        takeItem.target = self
        menu.addItem(takeItem)
        menu.addItem(.separator())
        menu.addItem(item("Preferences…", #selector(showPreferences), key: ","))
        menu.addItem(item("About WiShot", #selector(showAbout)))
        menu.addItem(.separator())
        menu.addItem(item("Quit WiShot", #selector(quit), key: "q"))
        statusItem.menu = menu
        updateHotKeyTitle()
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        return i
    }

    private func updateHotKeyTitle() {
        takeItem.title = "Take Screenshot\t\(settings.hotKeyDisplayName)"
        statusItem.button?.toolTip = "WiShot — \(settings.captureShortcutsDisplayName) to take a screenshot"
    }

    // MARK: Hotkey

    func registerHotKey() {
        if !hotKeys.register(settings.hotKey) {
            let alert = NSAlert()
            alert.messageText = "Could not register the hotkey \(settings.hotKeyDisplayName)"
            alert.informativeText = "Another app may already use it. Choose a different shortcut in Preferences."
            alert.runModal()
        }
        rightCommand.isEnabled = settings.rightCommandTap
        updateHotKeyTitle()
    }

    // MARK: Actions

    @objc private func takeScreenshotAction() {
        // Let the menu close before the screen is frozen.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in self?.takeScreenshot() }
    }

    func takeScreenshot() {
        guard session == nil else { return }
        guard ScreenGrabber.ensurePermission() else {
            showPermissionAlert()
            return
        }
        Task { @MainActor in
            do {
                let screens = settings.captureCursorScreenOnly ? ScreenGrabber.screenUnderCursor().map { [$0] } ?? NSScreen.screens : NSScreen.screens
                let captures = try await ScreenGrabber.captureScreens(screens)
                guard !captures.isEmpty else { return }
                let s = CaptureSession(captures: captures, settings: settings)
                s.onFinish = { self.session = nil }
                session = s
                s.start()
            } catch {
                let alert = NSAlert(error: error)
                alert.messageText = "Could not capture the screen"
                alert.runModal()
            }
        }
    }

    private func showPermissionAlert() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "WiShot needs Screen Recording permission"
        alert.informativeText = "Open System Settings → Privacy & Security → Screen Recording, enable WiShot, then try again."
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Later")
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func showPreferences() {
        if preferences == nil {
            preferences = PreferencesWindowController(settings: settings) { [weak self] in self?.registerHotKey() }
        }
        preferences?.show()
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "WiShot",
            .applicationVersion: WiShotCoreVersion.string,
            .credits: NSAttributedString(string: "A screenshot and annotation tool for macOS.\nPress \(settings.captureShortcutsDisplayName) to capture an area."),
        ])
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
