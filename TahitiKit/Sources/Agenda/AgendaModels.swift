import SwiftUI

enum AgendaAccess: Equatable, Sendable {
    case notDetermined, denied, restricted, writeOnly, authorized
}

enum AgendaSource: Hashable, Sendable {
    case events, reminders
}

struct AgendaCalendar: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let account: String
    let color: Color
    let source: AgendaSource
}

struct AgendaItem: Identifiable, Equatable, Sendable {
    /// Unique per occurrence of a repeating event.
    let id: String
    let source: AgendaSource
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let isRepeating: Bool
    let calendarID: String
    let color: Color
    let location: String?
    let callURL: URL?
    /// Identifier understood by Calendar and Reminders links.
    let externalID: String

    func isCurrent(at date: Date) -> Bool {
        source == .events && !isAllDay && start <= date && date < end
    }

    func isPast(at date: Date) -> Bool {
        source == .events && !isAllDay && end <= date
    }
}
