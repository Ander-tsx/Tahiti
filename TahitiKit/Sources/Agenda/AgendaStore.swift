import Foundation

/// The user's calendars and reminders.
protocol AgendaStore: Sendable {
    func access(to source: AgendaSource) -> AgendaAccess
    func requestAccess(to source: AgendaSource) async
    /// A connection made before access was granted keeps returning nothing, so it must be replaced.
    func reconnect() async
    func calendars(of source: AgendaSource) async -> [AgendaCalendar]
    func items(of source: AgendaSource, in interval: DateInterval, hiding calendarIDs: Set<String>) async
        -> [AgendaItem]
}
