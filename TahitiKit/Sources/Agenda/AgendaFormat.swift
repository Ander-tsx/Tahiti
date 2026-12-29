import Foundation

extension AgendaItem {
    var displayTitle: String {
        title.isEmpty ? String(localized: "Untitled") : title
    }
}

enum AgendaFormat {
    static func time(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        date.formatted(Date.FormatStyle(
            date: .omitted, time: .shortened, locale: locale, calendar: calendar, timeZone: calendar.timeZone
        ))
    }

    static func timeRange(of item: AgendaItem, calendar: Calendar, locale: Locale) -> String {
        guard item.end > item.start else { return time(item.start, calendar: calendar, locale: locale) }
        return (item.start ..< item.end).formatted(Date.IntervalFormatStyle(
            date: .omitted, time: .shortened, locale: locale, calendar: calendar, timeZone: calendar.timeZone
        ))
    }

    static func day(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        date.formatted(style(calendar: calendar, locale: locale).weekday(.wide).day().month(.wide))
    }

    static func weekday(_ date: Date, isWide: Bool, calendar: Calendar, locale: Locale) -> String {
        date.formatted(style(calendar: calendar, locale: locale).weekday(isWide ? .wide : .abbreviated))
    }

    static func month(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        date.formatted(style(calendar: calendar, locale: locale).month(.wide).year())
    }

    /// Minutes left, rounded up, or nil once the date has passed.
    static func countdown(to date: Date, from now: Date, locale: Locale) -> String? {
        let minutes = Int((date.timeIntervalSince(now) / 60 - 0.01).rounded(.up))
        guard minutes > 0 else { return nil }
        let style = Duration.UnitsFormatStyle(allowedUnits: [.hours, .minutes], width: .narrow)
        return Duration.seconds(minutes * 60).formatted(style.locale(locale))
    }

    private static func style(calendar: Calendar, locale: Locale) -> Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
    }
}
