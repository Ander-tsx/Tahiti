import Foundation

enum AgendaLinks {
    /// Calendar and Reminders have no public link format; these are the ones their own widgets and scripts use.
    static func item(_ item: AgendaItem) -> URL? {
        switch item.source {
        case .events:
            var url = URL(string: "ical://ekevent")
            if item.isRepeating { url?.append(path: occurrenceFormat.format(item.start)) }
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

    private static let occurrenceFormat = Date.VerbatimFormatStyle(
        format: """
        \(year: .padded(4))\(month: .twoDigits)\(day: .twoDigits)T\
        \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\(second: .twoDigits)Z
        """,
        timeZone: .gmt,
        calendar: Calendar(identifier: .gregorian)
    )
}
