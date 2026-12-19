import AppKit

/// Small floating notice near the menu bar (used after a quick save).
final class HUDPanel: NSPanel {
    @MainActor static let shared = HUDPanel()

    private let titleLabel = NSTextField(labelWithString: "")
    private let detailField = NSTextField(labelWithString: "")
    private let buttons = NSStackView()
    private var hideTimer: Timer?

    private init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 340, height: 90), styleMask: [.nonactivatingPanel, .titled, .closable, .fullSizeContentView, .utilityWindow], backing: .buffered, defer: false)
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        level = .floating
        isFloatingPanel = true
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isReleasedWhenClosed = false
        appearance = NSAppearance(named: .darkAqua)
        backgroundColor = NSColor(calibratedWhite: 0.14, alpha: 1)

        let content = NSView()
        contentView = content
        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLabel.textColor = .white
        detailField.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        detailField.textColor = NSColor(calibratedWhite: 0.85, alpha: 1)
        detailField.lineBreakMode = .byTruncatingMiddle
        buttons.orientation = .horizontal
        buttons.spacing = 8

        for v in [titleLabel, detailField, buttons] {
            v.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(v)
        }
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            titleLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            detailField.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            detailField.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            detailField.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            buttons.topAnchor.constraint(equalTo: detailField.bottomAnchor, constant: 10),
            buttons.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            buttons.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -12),
        ])
    }

    func showMessage(title: String, detail: String, buttonTitle: String, action: @escaping () -> Void) {
        hideTimer?.invalidate()
        titleLabel.stringValue = title
        detailField.stringValue = detail
        buttons.arrangedSubviews.forEach { buttons.removeArrangedSubview($0); $0.removeFromSuperview() }
        let primary = ActionButton(title: buttonTitle) { [weak self] in self?.orderOut(nil); action() }
        primary.keyEquivalent = "\r"
        buttons.addArrangedSubview(primary)
        buttons.addArrangedSubview(ActionButton(title: "Close") { [weak self] in self?.orderOut(nil) })

        layoutIfNeeded()
        setContentSize(contentView!.fittingSize)
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            setFrameOrigin(NSPoint(x: f.maxX - frame.width - 12, y: f.maxY - frame.height - 12))
        }
        orderFrontRegardless()
        hideTimer = Timer.scheduledTimer(withTimeInterval: 6, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.orderOut(nil) }
        }
    }
}

final class ActionButton: NSButton {
    private let handler: () -> Void
    init(title: String, action: @escaping () -> Void) {
        handler = action
        super.init(frame: .zero)
        self.title = title
        bezelStyle = .rounded
        controlSize = .small
        target = self
        self.action = #selector(fire)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fire() { handler() }
}
