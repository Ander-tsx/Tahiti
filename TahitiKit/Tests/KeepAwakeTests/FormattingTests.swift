@testable import KeepAwake
import XCTest

final class FormattingTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_100)

    func testCountdownTicksOnlyWhenTheTextChanges() {
        let entries = Array(CountdownSchedule(end: now + 150).entries(from: now, mode: .normal))
        XCTAssertEqual(entries.prefix(4).map { $0.timeIntervalSince(now) }, [0, 30, 90, 91])
        XCTAssertEqual(entries.last, now + 150)
        XCTAssertEqual(entries.count, 63)
    }

    func testStepsStayInRange() {
        XCTAssertEqual(PlanStep.longer(than: 3600), 4500)
        XCTAssertEqual(PlanStep.shorter(than: 3600), 3300)
        XCTAssertEqual(PlanStep.shorter(than: 300), 300)
        let first = PlanStep.firstTime(after: now)
        XCTAssertGreaterThanOrEqual(first.timeIntervalSince(now), 900)
        XCTAssertEqual(first.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 900), 0)
        XCTAssertEqual(PlanStep.earlier(than: first, now: now), first)
        XCTAssertEqual(PlanStep.later(than: first, now: now), first + 900)
    }
}
