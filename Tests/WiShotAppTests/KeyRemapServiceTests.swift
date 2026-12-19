import XCTest
@testable import WiShot
import WiShotCore

/// Read-only checks: never enables the remap on the test machine.
final class KeyRemapServiceTests: XCTestCase {
    func testRunCapturesOutputAndFailures() throws {
        XCTAssertEqual(try KeyRemapService.run("/bin/echo", ["hello"]).trimmingCharacters(in: .whitespacesAndNewlines), "hello")
        XCTAssertThrowsError(try KeyRemapService.run("/bin/sh", ["-c", "echo nope >&2; exit 3"])) { error in
            XCTAssertTrue(error.localizedDescription.contains("nope"))
        }
    }

    func testHidutilIsReadableAndAgentPathIsInUserLibrary() {
        let out = try? KeyRemapService.run(KeyRemap.hidutilPath, KeyRemap.getArguments)
        XCTAssertNotNil(out, "hidutil --get should work without privileges")
        XCTAssertTrue(KeyRemapService.agentURL.path.hasSuffix("/Library/LaunchAgents/com.new-wave-software.WiShot.keyremap.plist"))
    }
}
