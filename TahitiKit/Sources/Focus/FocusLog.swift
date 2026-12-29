import Foundation

/// Focused seconds per calendar day.
struct FocusLog: Codable, Equatable, Sendable {
    private static let retainedDays = 90
    private(set) var secondsByDay: [String: TimeInterval] = [:]

    func total(on date: Date, calendar: Calendar) -> TimeInterval {
        secondsByDay[Self.key(for: date, calendar: calendar)] ?? 0
    }

    /// Splits stretches that cross midnight between both days.
    mutating func add(_ interval: DateInterval, calendar: Calendar) {
        var start = interval.start
        while start < interval.end {
            let nextDay = calendar.dateInterval(of: .day, for: start)?.end ?? interval.end
            let end = min(nextDay, interval.end)
            secondsByDay[Self.key(for: start, calendar: calendar), default: 0] += end.timeIntervalSince(start)
            start = end
        }
        for key in secondsByDay.keys.sorted().dropLast(Self.retainedDays) {
            secondsByDay[key] = nil
        }
    }

    private static func key(for date: Date, calendar: Calendar) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
