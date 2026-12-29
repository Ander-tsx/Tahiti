import Foundation

enum AgendaLinks {
    /// Calendar and Reminders have no public link format; these are the ones their own widgets and scripts use.
    static func item(_ item: AgendaItem, calendar: Calendar) -> URL? {
        switch item.source {
        case .events:
            var url = URL(string: "ical://ekevent")
            if item.isRepeating { url?.append(path: occurrence(of: item, calendar: calendar)) }
            url?.append(path: item.externalID)
            url?.append(queryItems: [.init(name: "method", value: "show"), .init(name: "options", value: "more")])
            return url
        case .reminders:
            return URL(string: "x-apple-reminderkit://REMCDReminder")?.appending(path: item.externalID)
        }
    }

    static func privacySettings(for source: AgendaSource) -> URL? {
        let pane = source == .events ? "Privacy_Calendars" : "Privacy_Reminders"
        return URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")
    }

    /// All-day events have no time zone, so theirs is the local date rather than the same instant in GMT.
    private static func occurrence(of item: AgendaItem, calendar: Calendar) -> String {
        Date.VerbatimFormatStyle(
            format: """
            \(year: .padded(4))\(month: .twoDigits)\(day: .twoDigits)T\
            \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\
            \(second: .twoDigits)Z
            """,
            timeZone: item.isAllDay ? calendar.timeZone : .gmt,
            calendar: Calendar(identifier: .gregorian)
        )
        .format(item.start)
    }
}
