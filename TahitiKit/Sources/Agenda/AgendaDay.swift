import Foundation

enum AgendaDay {
    /// Items overlapping the day, all-day first, then by time.
    static func items(on day: Date, from items: [AgendaItem], calendar: Calendar) -> [AgendaItem] {
        guard let interval = calendar.dateInterval(of: .day, for: day) else { return [] }
        return items
            .filter { $0.overlaps(interval) }
            .sorted { ($0.isAllDay ? 0 : 1, $0.start, $0.title) < ($1.isAllDay ? 0 : 1, $1.start, $1.title) }
    }
}

extension AgendaItem {
    func overlaps(_ interval: DateInterval) -> Bool {
        start < interval.end && (end > interval.start || start == end && start >= interval.start)
    }
}
