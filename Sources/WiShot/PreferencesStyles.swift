import SwiftUI
import WiShotCore

extension Color {
    static let wiAccent = Color(nsColor: Theme.accent)
    static let wiPanel = Color(nsColor: Theme.panel)
    static let wiText = Color(nsColor: Theme.text)
    static let wiDim = Color(red: 0.604, green: 0.596, blue: 0.631)
    static let wiLine = Color.white.opacity(0.1)
    static let wiCard = Color.white.opacity(0.05)
    static let wiError = Color(red: 1, green: 0.42, blue: 0.4)
}

enum PrefSection: String, CaseIterable, Identifiable {
    case capture, saving, general

    var id: String { rawValue }
    var items: [PrefItem] {
        switch self {
        case .capture: [.rightCommand, .rightOption, .hotKey, .clickOutside, .cursorScreen]
        case .saving: [.folder]
        case .general: [.launchAtLogin]
        }
    }
}

enum PrefItem: String, Identifiable {
    case rightCommand, rightOption, hotKey, clickOutside, cursorScreen, folder, launchAtLogin

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rightCommand: "Tap right Command to capture"
        case .rightOption: "Use right Option as the hotkey"
        case .hotKey: "Capture hotkey"
        case .clickOutside: "Click outside to copy and close"
        case .cursorScreen: "Capture only the screen under the pointer"
        case .folder: "Quick-save folder"
        case .launchAtLogin: "Launch at login"
        }
    }

    var symbol: String {
        switch self {
        case .rightCommand: "command"
        case .rightOption: "option"
        case .hotKey: "keyboard"
        case .clickOutside: "cursorarrow.click.2"
        case .cursorScreen: "display"
        case .folder: "folder"
        case .launchAtLogin: "power"
        }
    }

    @MainActor func detail(_ m: PreferencesModel) -> String {
        switch self {
        case .rightCommand: "A quick tap on its own starts a capture; right ⌘ still works in shortcuts."
        case .rightOption:
            "Remaps right ⌥ to F13 system-wide, no extra permissions. It stops working as a modifier; left ⌥ is unaffected."
        case .hotKey:
            m.useRightOption ? "Right Option is the hotkey (it sends F13)." : "Click, then press a shortcut. Delete resets it."
        case .clickOutside: "Otherwise a click outside starts a new selection."
        case .cursorScreen: "Faster with several displays; the other screens stay usable."
        case .folder: m.saveDirectoryDisplay
        case .launchAtLogin: "Starts WiShot in the menu bar when you log in."
        }
    }

    @MainActor func error(_ m: PreferencesModel) -> String? {
        switch self {
        case .rightOption: m.remapError
        case .launchAtLogin: m.launchError
        default: nil
        }
    }

    @MainActor func toggle(_ m: PreferencesModel) -> Binding<Bool>? {
        switch self {
        case .rightCommand: Binding { m.rightCommandTap } set: { m.rightCommandTap = $0 }
        case .rightOption: Binding { m.useRightOption } set: { m.useRightOption = $0 }
        case .clickOutside: Binding { m.copyOnClickOutside } set: { m.copyOnClickOutside = $0 }
        case .cursorScreen: Binding { m.captureCursorScreenOnly } set: { m.captureCursorScreenOnly = $0 }
        case .launchAtLogin: Binding { m.launchAtLogin } set: { m.launchAtLogin = $0 }
        case .hotKey, .folder: nil
        }
    }
}

/// Graphite cards, each with its section name as a yellow tab on the top edge.
struct PreferencesView: View {
    @ObservedObject var model: PreferencesModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Preferences").font(.system(size: 22, weight: .bold)).foregroundStyle(Color.wiText)
                Spacer()
                Text("WiShot \(WiShotCoreVersion.string)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Color.wiDim)
            }
            ForEach(PrefSection.allCases) { section in
                VStack(spacing: 0) {
                    ForEach(section.items) { item in
                        if item != section.items.first { Color.wiLine.frame(height: 1) }
                        PrefRow(item: item, model: model)
                    }
                }
                .padding(EdgeInsets(top: 10, leading: 14, bottom: 2, trailing: 14))
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.wiCard))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.wiLine))
                .overlay(alignment: .topLeading) {
                    Text(section.rawValue.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(1.2)
                        .foregroundStyle(Color.wiPanel)
                        .padding(.horizontal, 8).frame(height: 18)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Color.wiAccent))
                        .offset(x: 12, y: -9)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.top, 26)
            }
            Text("While selecting: Return copies, ⌘S saves, Esc cancels.")
                .font(.system(size: 11)).foregroundStyle(Color.wiDim)
                .frame(maxWidth: .infinity).padding(.top, 16)
        }
        .padding(EdgeInsets(top: 42, leading: 20, bottom: 18, trailing: 20))
        .frame(width: 460)
        .fixedSize()
        .background(Color.wiPanel)
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
    }
}

private struct PrefRow: View {
    let item: PrefItem
    @ObservedObject var model: PreferencesModel

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.symbol).font(.system(size: 13, weight: .medium)).foregroundStyle(Color.wiDim)
                .frame(width: 18).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title).font(.system(size: 13, weight: .medium)).foregroundStyle(Color.wiText)
                Text(item.detail(model))
                    .font(.system(size: 11, design: item == .folder ? .monospaced : .default))
                    .foregroundStyle(Color.wiDim)
                    .lineLimit(item == .folder ? 1 : nil).truncationMode(.middle)
                    .fixedSize(horizontal: false, vertical: true)
                if let error = item.error(model) {
                    Text(error).font(.system(size: 11)).foregroundStyle(Color.wiError).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            if let binding = item.toggle(model) {
                Toggle(item.title, isOn: binding).labelsHidden().toggleStyle(SquareToggleStyle())
            } else if item == .hotKey {
                HotKeyRecorder(combo: $model.hotKey, keys: model.hotKeyParts, isEnabled: !model.useRightOption)
                    .fixedSize()
                    .accessibilityLabel("Capture hotkey")
            } else {
                Button("Choose…", action: model.chooseFolder).buttonStyle(PlateButtonStyle())
            }
        }
        .padding(.vertical, 10)
    }
}

/// A squared switch, rounded like the rail's buttons: yellow with graphite ink when on.
struct SquareToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            RoundedRectangle(cornerRadius: 7).fill(configuration.isOn ? Color.wiAccent : Color.white.opacity(0.15))
                .frame(width: 38, height: 22)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    RoundedRectangle(cornerRadius: 4).fill(configuration.isOn ? Color.wiPanel : Color.wiText)
                        .frame(width: 16, height: 16).padding(3)
                }
                .animation(.snappy(duration: 0.15), value: configuration.isOn)
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? "on" : "off")
    }
}

/// Quiet graphite button for secondary actions.
struct PlateButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Color.wiText)
            .padding(.horizontal, 12).frame(height: 26)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color.white.opacity(configuration.isPressed ? 0.16 : 0.08)))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.white.opacity(0.14)))
    }
}
