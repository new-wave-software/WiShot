import XCTest
@testable import WiShotCore

final class KeyRemapTests: XCTestCase {
    func testHidutilArguments() {
        let on = KeyRemap.hidutilArguments(enable: true)
        XCTAssertEqual(on.prefix(2), ["property", "--set"])
        XCTAssertTrue(on[2].contains("0x7000000E6"), "source is right Option")
        XCTAssertTrue(on[2].contains("0x700000068"), "destination is F13")
        XCTAssertEqual(KeyRemap.hidutilArguments(enable: false)[2], "{\"UserKeyMapping\":[]}")
        XCTAssertEqual(KeyRemap.getArguments, ["property", "--get", "UserKeyMapping"])
    }

    func testDetectsActiveMappingInHidutilOutput() {
        let none = """
        RegistryID  Key                   Value
        10000093c   UserKeyMapping   (null)
        10000096d   UserKeyMapping   (null)
        """
        XCTAssertFalse(KeyRemap.isActive(in: none))
        let decimal = """
        10000093c   UserKeyMapping   (
            {
                HIDKeyboardModifierMappingDst = 30064771176;
                HIDKeyboardModifierMappingSrc = 30064771302;
            }
        )
        """
        XCTAssertTrue(KeyRemap.isActive(in: decimal))
        XCTAssertTrue(KeyRemap.isActive(in: "Src = 0x7000000e6; Dst = 0x700000068"))
        XCTAssertFalse(KeyRemap.isActive(in: "HIDKeyboardModifierMappingSrc = 30064771302;"), "source alone is not our mapping")
    }

    func testLaunchAgentPlist() throws {
        let data = try KeyRemap.launchAgentPlist()
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as! [String: Any]
        XCTAssertEqual(plist["Label"] as? String, "com.new-wave-software.WiShot.keyremap")
        XCTAssertEqual(plist["RunAtLoad"] as? Bool, true)
        let args = plist["ProgramArguments"] as! [String]
        XCTAssertEqual(args.first, "/usr/bin/hidutil")
        XCTAssertEqual(Array(args.dropFirst()), KeyRemap.hidutilArguments(enable: true))
    }
}
