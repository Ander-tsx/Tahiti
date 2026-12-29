import Foundation

/// Six full weeks around a month, starting on the calendar's first weekday.
struct MonthGrid: Equatable {
    let month: Date
    let days: [Date]
    let interval: DateInterval

    init(containing date: Date, calendar: Calendar) {
        month = calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: month)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        let first = month
        days = (0 ..< 42).compactMap { calendar.date(byAdding: .day, value: $0 - leading, to: first) }
        let start = days.first ?? first
        interval = DateInterval(start: start, end: calendar.date(byAdding: .day, value: 42, to: start) ?? start)
    }

    static func weekdaySymbols(calendar: Calendar) -> [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return (0 ..< symbols.count).map { symbols[($0 + calendar.firstWeekday - 1) % symbols.count] }
    }
}
