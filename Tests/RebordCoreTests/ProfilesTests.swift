import XCTest
@testable import RebordCore

final class ProfilesTests: XCTestCase {
    private let general = Layout(edges: ["right": "volume"])

    func testAppWithoutProfileUsesGeneralLayout() {
        let profiles = Profiles(general: general)
        XCTAssertEqual(profiles.layout(for: "a"), general)
        XCTAssertFalse(profiles.isDisabled(in: "a"))
        XCTAssertFalse(profiles.isDisabled(in: nil))
    }

    func testDisabledApp() {
        let profiles = Profiles(general: general, apps: ["jeu": AppProfile(name: "Jeu", layout: nil)])
        XCTAssertTrue(profiles.isDisabled(in: "jeu"))
        XCTAssertFalse(profiles.isDisabled(in: "autre"))
    }

    func testEditingAnAppLayoutLeavesGeneralUntouched() {
        var profiles = Profiles(general: general, apps: ["a": AppProfile(name: "A", layout: general)])
        profiles.edit(for: "a") { $0.edges["right"] = "microphone" }
        XCTAssertEqual(profiles.layout(for: "a").edges["right"], "microphone")
        XCTAssertEqual(profiles.general, general)

        profiles.edit(for: "b") { $0.edges["right"] = "none" }
        XCTAssertEqual(profiles.general.edges["right"], "none")
    }
}
