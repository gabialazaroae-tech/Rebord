import XCTest
@testable import RebordCore

final class EdgeSliderTests: XCTestCase {
    private var slider = EdgeSlider()

    private func touch(_ x: Double, _ y: Double, id: Int32 = 1, typing: Double = 10) -> [SliderEvent] {
        slider.process([Touch(id: id, x: x, y: y)], secondsSinceTyping: typing)
    }

    private func lift() -> [SliderEvent] {
        slider.process([], secondsSinceTyping: 10)
    }

    func testSlideUpRightEdge() {
        XCTAssertEqual(touch(0.98, 0.30), [])
        XCTAssertEqual(touch(0.98, 0.35), [.began(.right)])
        XCTAssertEqual(touch(0.98, 0.46), [.step(.right, 2)])
        XCTAssertEqual(lift(), [.ended(.right)])
    }

    func testSlideDownLeftEdge() {
        _ = touch(0.02, 0.80)
        XCTAssertEqual(touch(0.02, 0.75), [.began(.left)])
        XCTAssertEqual(touch(0.02, 0.69), [.step(.left, -1)])
    }

    func testSlideRightOnTopEdge() {
        _ = touch(0.40, 0.97)
        XCTAssertEqual(touch(0.45, 0.97), [.began(.top)])
        XCTAssertEqual(touch(0.56, 0.97), [.step(.top, 2)])
    }

    func testSlideLeftOnBottomEdge() {
        _ = touch(0.60, 0.03)
        XCTAssertEqual(touch(0.55, 0.03), [.began(.bottom)])
        XCTAssertEqual(touch(0.49, 0.03), [.step(.bottom, -1)])
    }

    func testFingerComingFromCentreIsIgnored() {
        _ = touch(0.50, 0.30)
        XCTAssertEqual(touch(0.99, 0.50), [])
        XCTAssertEqual(touch(0.99, 0.80), [])
    }

    func testTouchRightAfterTypingIsIgnored() {
        _ = touch(0.98, 0.30, typing: 0.1)
        XCTAssertEqual(touch(0.98, 0.60), [])
    }

    func testHorizontalMoveFromEdgeIsIgnored() {
        _ = touch(0.98, 0.30)
        XCTAssertEqual(touch(0.70, 0.40), [])
        XCTAssertEqual(touch(0.98, 0.60), [])
    }

    func testSecondFingerEndsSlideUntilAllLifted() {
        _ = touch(0.98, 0.30)
        _ = touch(0.98, 0.40)
        let two = [Touch(id: 1, x: 0.98, y: 0.4), Touch(id: 2, x: 0.5, y: 0.5)]
        XCTAssertEqual(slider.process(two, secondsSinceTyping: 10), [.ended(.right)])
        XCTAssertEqual(touch(0.98, 0.60), [])
        _ = lift()
        _ = touch(0.98, 0.30)
        XCTAssertEqual(touch(0.98, 0.40), [.began(.right)])
    }
}
