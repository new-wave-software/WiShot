import XCTest
@testable import WiShotCore

final class FileNamingTests: XCTestCase {
    func testScreenshotNameUsesMacOSPattern() {
        var comps = DateComponents()
        comps.year = 2026; comps.month = 10; comps.day = 16
        comps.hour = 9; comps.minute = 7; comps.second = 33
        let date = Calendar(identifier: .gregorian).date(from: comps)!
        XCTAssertEqual(FileNaming.screenshotName(for: date), "Screenshot 2026-10-16 at 09.07.33.png")
    }
}
