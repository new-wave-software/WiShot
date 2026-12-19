import AppKit
import XCTest
import WiShotCore
@testable import WiShot

/// Timing harness for the paths a user feels. Opt-in, since timings are noisy on CI:
///     WISHOT_BENCH=1 swift test -c release --filter PerfBenchTests
/// The screen-grab line needs Screen Recording access for the terminal running it.
@MainActor
final class PerfBenchTests: XCTestCase {
    private func noisyScreenImage(width: Int, height: Int, space: CGColorSpace) -> CGImage {
        let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<4000 {
            ctx.setFillColor(CGColor(red: .random(in: 0...1, using: &rng), green: .random(in: 0...1, using: &rng), blue: .random(in: 0...1, using: &rng), alpha: 1))
            ctx.fill(CGRect(x: .random(in: 0..<Double(width)), y: .random(in: 0..<Double(height)), width: .random(in: 5...300), height: .random(in: 5...60)))
        }
        return ctx.makeImage()!
    }

    private func ms(_ body: () -> Void) -> Double {
        let t = DispatchTime.now().uptimeNanoseconds
        body()
        return Double(DispatchTime.now().uptimeNanoseconds - t) / 1e6
    }

    private func stat(_ a: [Double]) -> String {
        let s = a.sorted()
        return String(format: "median %.2f ms  p90 %.2f ms", s[s.count / 2], s[min(s.count - 1, Int(Double(s.count) * 0.9))])
    }

    /// Copy promises PNG/TIFF instead of encoding up front; a paste must still get valid images of the right size.
    func testCopiedImageIsPastable() throws {
        let ctx = CGContext(data: nil, width: 64, height: 32, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: 64, height: 32))
        let pb = NSPasteboard(name: NSPasteboard.Name("com.new-wave-software.WiShot.tests.\(UUID().uuidString)"))
        defer { pb.releaseGlobally() }
        Pasteboard.copy(image: ctx.makeImage()!, to: pb)

        for type in [NSPasteboard.PasteboardType.png, .tiff] {
            let data = try XCTUnwrap(pb.data(forType: type), "\(type.rawValue) missing")
            let rep = try XCTUnwrap(NSBitmapImageRep(data: data))
            XCTAssertEqual(rep.pixelsWide, 64)
            XCTAssertEqual(rep.pixelsHigh, 32)
        }
        XCTAssertNotNil(NSImage(pasteboard: pb))
    }

    func testBenchmark() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["WISHOT_BENCH"] == "1", "set WISHOT_BENCH=1 to run")
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.accessory)
        let screen = NSScreen.main!
        let scale = screen.backingScaleFactor
        let size = screen.frame.size
        let space = screen.colorSpace?.cgColorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        let image = noisyScreenImage(width: Int(size.width * scale), height: Int(size.height * scale), space: space)
        let capture = ScreenCapture(screen: screen, image: image)
        let suite = "com.new-wave-software.WiShot.bench"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let session = CaptureSession(captures: [capture], settings: WiShotCore.Settings(defaults: defaults))
        let pb = NSPasteboard(name: NSPasteboard.Name("com.new-wave-software.WiShot.bench"))
        defer { pb.releaseGlobally() }

        var out = "\n=== WiShot bench (\(Int(size.width))x\(Int(size.height)) @\(scale)x) ===\n"

        var window: OverlayWindow!
        let open = ms {
            window = OverlayWindow(capture: capture, session: session)
            window.orderFrontRegardless()
            window.displayIfNeeded()
        }
        out += String(format: "overlay open + first frame: %.1f ms\n", open)
        let view = window.contentView as! OverlayView
        func ev(_ t: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat) -> NSEvent {
            NSEvent.mouseEvent(with: t, location: NSPoint(x: x, y: y), modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                               context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        }

        var hover: [Double] = []
        for i in 0..<60 {
            hover.append(ms { view.mouseMoved(with: ev(.mouseMoved, 100 + CGFloat(i) * 7, 100 + CGFloat(i) * 4)); view.displayIfNeeded() })
        }
        view.mouseDown(with: ev(.leftMouseDown, 100, 100))
        var dragFrames: [Double] = []
        for i in 1...120 {
            dragFrames.append(ms { view.mouseDragged(with: ev(.leftMouseDragged, 100 + CGFloat(i) * 6, 100 + CGFloat(i) * 4)); view.displayIfNeeded() })
        }
        view.mouseUp(with: ev(.leftMouseUp, 820, 580))
        out += "hover frame:       \(stat(hover))\nselect drag frame: \(stat(dragFrames))\n"

        func copyTimes() -> [Double] {
            (0..<5).map { _ in ms { let img = view.composeImage()!; Pasteboard.copy(image: img, to: pb) } }
        }
        let selCopy = copyTimes()
        view.maximizeSelection()
        let fullCopy = copyTimes()
        let pasteFull = ms { _ = pb.data(forType: .png) }
        out += "copy 720x480 selection: \(stat(selCopy))\ncopy full screen:       \(stat(fullCopy))\n"
        out += String(format: "first PNG paste of full screen (paid by the pasting app): %.1f ms\n", pasteFull)
        window.orderOut(nil)

        if CGPreflightScreenCaptureAccess() {
            var caps: [Double] = []
            for _ in 0..<5 {
                let t = DispatchTime.now().uptimeNanoseconds
                _ = try await ScreenGrabber.captureScreens([screen])
                caps.append(Double(DispatchTime.now().uptimeNanoseconds - t) / 1e6)
            }
            out += "screen grab (1st includes display list): " + caps.map { String(format: "%.0f", $0) }.joined(separator: ", ") + " ms\n"
        } else {
            out += "screen grab: skipped (no Screen Recording access for this terminal)\n"
        }
        print(out)
    }
}
