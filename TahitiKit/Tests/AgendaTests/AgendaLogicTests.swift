@testable import Agenda
import XCTest

final class AgendaLogicTests: XCTestCase {
    private let calendar = testCalendar()
    private let locale = Locale(identifier: "en_US")

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(
            year: year, month: month, day: day, hour: hour, minute: minute
        )))
    }

    func testGridStartsOnTheFirstWeekday() throws {
        let day = try date(2026, 12, 28)
        let monday = MonthGrid(containing: day, calendar: calendar)
        XCTAssertEqual(monday.days.count, 42)
        XCTAssertEqual(monday.days.first, try date(2026, 11, 30))
        let sunday = MonthGrid(containing: day, calendar: testCalendar(firstWeekday: 1))
        XCTAssertEqual(sunday.days.first, try date(2026, 11, 29))
        XCTAssertEqual(MonthGrid.weekdaySymbols(calendar: calendar), ["M", "T", "W", "T", "F", "S", "S"])
    }

    func testGridDaysAreMidnightsAcrossDaylightSaving() throws {
        let calendar = testCalendar("Europe/Madrid")
        let march = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 15)))
        let grid = MonthGrid(containing: march, calendar: calendar)
        XCTAssertTrue(grid.days.allSatisfy { calendar.startOfDay(for: $0) == $0 })
        XCTAssertEqual(Set(grid.days).count, 42)
    }

    func testDayItemsRespectBoundariesAndOrder() throws {
        let day = try date(2026, 5, 10)
        let endsAtMidnight = try item("Before", start: date(2026, 5, 9, 23), minutes: 60)
        let crosses = try item("Crosses", start: date(2026, 5, 9, 23), minutes: 120)
        let late = try item("Late", start: date(2026, 5, 10, 18))
        let allDay = item("Holiday", start: day, minutes: 1439, isAllDay: true)
        let reminder = item("Reminder", start: day, minutes: 0, isAllDay: true, source: .reminders)
        let tomorrow = try item("Tomorrow", start: date(2026, 5, 11), minutes: 0)
        let result = AgendaDay.items(
            on: day, from: [late, crosses, allDay, endsAtMidnight, tomorrow, reminder], calendar: calendar
        )
        XCTAssertEqual(result.map(\.title), ["Holiday", "Reminder", "Crosses", "Late"])
    }

    func testScheduleBoundaries() {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let event = item("Call", start: start)
        let schedule = UpcomingSchedule(
            items: [event, item("Holiday", start: start, isAllDay: true)], leadMinutes: 10
        )
        XCTAssertNil(schedule.highlighted(at: start - 601))
        XCTAssertEqual(schedule.nextChange(after: start - 5000), start - 600)
        XCTAssertEqual(schedule.highlighted(at: start - 600), event)
        XCTAssertEqual(schedule.nextChange(after: start - 600), start)
        XCTAssertEqual(schedule.nextChange(after: start), start + 300)
        XCTAssertEqual(schedule.highlighted(at: start + 299), event)
        XCTAssertNil(schedule.highlighted(at: start + 300))
        XCTAssertNil(schedule.nextChange(after: start + 300))
        XCTAssertEqual(schedule.needingNotice(at: start - 600), [event])
        XCTAssertEqual(schedule.needingNotice(at: start + 60), [])
    }

    func testUpcomingEventWinsOverOneThatBegan() {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let schedule = UpcomingSchedule(
            items: [item("First", start: start), item("Second", start: start + 360)], leadMinutes: 10
        )
        XCTAssertEqual(schedule.highlighted(at: start + 60)?.title, "Second")
    }

    func testCalendarLinks() throws {
        let start = try date(2026, 5, 10, 18)
        XCTAssertEqual(
            AgendaLinks.item(item("One", start: start), calendar: calendar)?.absoluteString,
            "ical://ekevent/ID-1?method=show&options=more"
        )
        XCTAssertEqual(
            AgendaLinks.item(item("Weekly", start: start, isRepeating: true), calendar: calendar)?.absoluteString,
            "ical://ekevent/20260511T000000Z/ID-1?method=show&options=more"
        )
        let midnight = try date(2026, 5, 10, 0)
        XCTAssertEqual(
            AgendaLinks.item(
                item("Birthday", start: midnight, isAllDay: true, isRepeating: true), calendar: calendar
            )?.absoluteString,
            "ical://ekevent/20260510T000000Z/ID-1?method=show&options=more"
        )
        XCTAssertEqual(
            AgendaLinks.item(item("Buy", start: start, source: .reminders), calendar: calendar)?.absoluteString,
            "x-apple-reminderkit://REMCDReminder/ID-1"
        )
    }

    func testTimesFollowTheLocale() throws {
        let start = try date(2026, 5, 10, 18)
        XCTAssertEqual(AgendaFormat.time(start, calendar: calendar, locale: Locale(identifier: "en_GB")), "18:00")
        XCTAssertTrue(AgendaFormat.time(start, calendar: calendar, locale: locale).hasPrefix("6:00"))
        XCTAssertEqual(AgendaFormat.countdown(to: start, from: start - 61, locale: locale), "2m")
        XCTAssertEqual(AgendaFormat.countdown(to: start, from: start - 600, locale: locale), "10m")
        XCTAssertNil(AgendaFormat.countdown(to: start, from: start, locale: locale))
    }
}
