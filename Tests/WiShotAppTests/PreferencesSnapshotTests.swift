import AppKit
import SwiftUI
import XCTest
import WiShotCore
@testable import WiShot

/// Lays out the Preferences window offscreen. Set WISHOT_SNAPSHOT_DIR to also write it as a PNG.
@MainActor
final class PreferencesSnapshotTests: XCTestCase {
    func testLaysOut() throws {
        let suite = "com.new-wave-software.WiShot.prefsnapshots"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let model = PreferencesModel(settings: WiShotCore.Settings(defaults: defaults), onHotKeyChange: {})
        model.copyOnClickOutside = true // show one switch in its on state

        let host = NSHostingView(rootView: PreferencesView(model: model))
        let size = host.fittingSize
        XCTAssertEqual(size.width, 460)
        XCTAssertLessThan(size.height, 760, "must fit a small laptop screen")
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        guard let dir = ProcessInfo.processInfo.environment["WISHOT_SNAPSHOT_DIR"],
              let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: dir).appendingPathComponent("preferences.png"))
    }
}
