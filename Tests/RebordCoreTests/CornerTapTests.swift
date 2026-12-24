import XCTest
@testable import RebordCore

final class CornerTapTests: XCTestCase {
    private var detector = CornerTapDetector()

    private func frame(
        _ points: [(Double, Double)], at time: Double, typing: Double = 10, clicking: Bool = false
    ) -> TrackpadCorner? {
        let touches = points.enumerated().map { Touch(id: Int32($0.offset), x: $0.element.0, y: $0.element.1) }
        return detector.process(touches, time: time, secondsSinceTyping: typing, clicking: clicking)
    }

    func testQuickTapInEachCorner() {
        let corners: [((Double, Double), TrackpadCorner)] = [
            ((0.02, 0.98), .topLeft), ((0.98, 0.98), .topRight),
            ((0.02, 0.02), .bottomLeft), ((0.98, 0.02), .bottomRight),
        ]
        for (point, expected) in corners {
            XCTAssertNil(frame([point], at: 0))
            XCTAssertEqual(frame([], at: 0.1), expected)
        }
    }

    func testLongPressIsIgnored() {
        _ = frame([(0.02, 0.98)], at: 0)
        XCTAssertNil(frame([], at: 1))
    }

    func testMovingFingerIsIgnored() {
        _ = frame([(0.98, 0.02)], at: 0)
        _ = frame([(0.98, 0.10)], at: 0.05)
        XCTAssertNil(frame([], at: 0.1))
    }

    func testPhysicalClickIsIgnored() {
        _ = frame([(0.98, 0.02)], at: 0)
        _ = frame([(0.98, 0.02)], at: 0.05, clicking: true)
        XCTAssertNil(frame([], at: 0.1))
    }

    func testTwoFingersAndTypingAreIgnored() {
        _ = frame([(0.98, 0.02), (0.5, 0.5)], at: 0)
        XCTAssertNil(frame([], at: 0.1))
        _ = frame([(0.98, 0.02)], at: 1, typing: 0.1)
        XCTAssertNil(frame([], at: 1.1))
    }
}
