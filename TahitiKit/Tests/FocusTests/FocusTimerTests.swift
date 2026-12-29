@testable import Focus
import XCTest

final class FocusTimerTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var settings = FocusSettings()

    func testPauseAndResumeKeepRemainingTime() {
        var timer = FocusTimer(settings: settings)
        timer.start(at: start)
        timer.pause(at: start + 600)
        XCTAssertEqual(timer.remaining(at: start + 9000), 900)
        timer.start(at: start + 9000)
        XCTAssertEqual(timer.endDate, start + 9900)
    }

    func testExtendingAffectsEveryState() {
        var timer = FocusTimer(settings: settings)
        timer.extend(by: 300)
        XCTAssertEqual(timer.remaining(at: start), 1800)
        timer.start(at: start)
        timer.extend(by: 300)
        XCTAssertEqual(timer.endDate, start + 2100)
        timer.pause(at: start + 100)
        timer.extend(by: 300)
        XCTAssertEqual(timer.remaining(at: start), 2300)
        XCTAssertEqual(timer.duration, 2400)
    }

    func testLongBreakFollowsTheConfiguredNumberOfSessions() {
        settings.sessionsBeforeLongBreak = 2
        settings.startsFocusAutomatically = true
        var timer = FocusTimer(settings: settings)
        var now = start
        var phases: [FocusPhase] = []
        timer.start(at: now)
        for _ in 0 ..< 5 {
            now = timer.endDate ?? now
            XCTAssertNotNil(timer.finishIfDue(at: now, settings: settings))
            phases.append(timer.phase)
        }
        XCTAssertEqual(phases, [.shortBreak, .focus, .longBreak, .focus, .shortBreak])
        XCTAssertEqual(timer.completedSessions, 1)
    }

    func testDoesNotFinishEarly() {
        var timer = FocusTimer(settings: settings)
        timer.start(at: start)
        XCTAssertNil(timer.finishIfDue(at: start + 1499, settings: settings))
    }

    func testFinishingWhileAwayWaitsForTheUser() {
        settings.startsFocusAutomatically = true
        var timer = FocusTimer(settings: settings)
        timer.start(at: start)
        let completion = timer.finishIfDue(at: start + 30000, settings: settings)
        XCTAssertEqual(completion, .init(phase: .focus, wasAway: true))
        XCTAssertEqual(timer.phase, .shortBreak)
        XCTAssertTrue(timer.isIdle)
        XCTAssertEqual(timer.completedSessions, 1)
    }

    func testSkippingDoesNotCountASession() {
        var timer = FocusTimer(settings: settings)
        timer.skip(at: start, settings: settings)
        XCTAssertTrue(timer.isIdle)
        XCTAssertEqual(timer.phase, .shortBreak)
        XCTAssertEqual(timer.completedSessions, 0)
        timer.start(at: start)
        timer.skip(at: start, settings: settings)
        XCTAssertEqual(timer.phase, .focus)
        XCTAssertTrue(timer.isIdle)
    }

    func testClockMovedBackNeverExceedsDuration() {
        var timer = FocusTimer(settings: settings)
        timer.start(at: start)
        XCTAssertEqual(timer.remaining(at: start - 5000), 1500)
        XCTAssertNil(timer.focusedInterval(at: start - 5000))
    }

    func testLogSplitsAtMidnight() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Mexico_City"))
        let midnight = calendar.startOfDay(for: start)
        var log = FocusLog()
        log.add(DateInterval(start: midnight - 600, end: midnight + 300), calendar: calendar)
        XCTAssertEqual(log.total(on: midnight - 1, calendar: calendar), 600)
        XCTAssertEqual(log.total(on: midnight, calendar: calendar), 300)
    }

    func testCountdownFormatting() {
        XCTAssertEqual(FocusFormat.countdown(1500), "25:00")
        XCTAssertEqual(FocusFormat.countdown(59.2), "01:00")
        XCTAssertEqual(FocusFormat.countdown(0), "00:00")
        XCTAssertEqual(FocusFormat.countdown(4200), "1:10:00")
        XCTAssertTrue(FocusFormat.total(0).contains("0"))
    }
}
