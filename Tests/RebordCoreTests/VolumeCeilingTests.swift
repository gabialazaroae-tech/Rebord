import XCTest
@testable import RebordCore

final class VolumeCeilingTests: XCTestCase {
    func testWithoutCeiling() {
        XCTAssertEqual(limitedVolume(current: 0.95, delta: 0.25, ceiling: nil), 1)
        XCTAssertEqual(limitedVolume(current: 0.05, delta: -0.25, ceiling: nil), 0)
    }

    func testStopsAtCeiling() {
        XCTAssertEqual(limitedVolume(current: 0.5, delta: 0.25, ceiling: 0.7), 0.7)
    }

    func testAlreadyAboveCeilingIsNotLoweredByRaising() {
        XCTAssertEqual(limitedVolume(current: 0.9, delta: 0.0625, ceiling: 0.7), 0.9)
        XCTAssertEqual(limitedVolume(current: 0.875, delta: -0.125, ceiling: 0.5), 0.75)
    }
}
