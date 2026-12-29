@testable import Media
import XCTest

final class PlaybackScheduleTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    func testTicksOnHalfSecondsOfMedia() {
        let schedule = PlaybackSchedule(clock: PlaybackClock(elapsed: 10.2, anchor: start, rate: 2), duration: 60)
        let offsets = schedule.entries(from: start, mode: .normal).prefix(4).map { $0.timeIntervalSince(start) }
        for (offset, expected) in zip(offsets, [0, 0.15, 0.4, 0.65]) {
            XCTAssertEqual(offset, expected, accuracy: 0.001)
        }
    }

    func testStopsWhilePausedAndAtTheEnd() {
        let paused = PlaybackSchedule(clock: PlaybackClock(elapsed: 5, anchor: start), duration: 60)
        XCTAssertEqual(Array(paused.entries(from: start, mode: .normal)).count, 1)
        let ending = PlaybackSchedule(clock: PlaybackClock(elapsed: 59, anchor: start, rate: 1), duration: 60)
        XCTAssertEqual(Array(ending.entries(from: start, mode: .normal)).count, 3)
    }

    func testFormatsHoursOnlyForLongMedia() {
        XCTAssertEqual(PlaybackTime.text(75.9, in: 200), "1:15")
        XCTAssertEqual(PlaybackTime.text(75, in: 4000), "0:01:15")
    }
}
