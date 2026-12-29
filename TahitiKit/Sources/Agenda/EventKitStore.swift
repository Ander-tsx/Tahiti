import EventKit
import SwiftUI

/// Queries run on this actor because EventKit blocks while reading large calendars.
actor EventKitStore: AgendaStore {
    private lazy var store = EKEventStore()

    nonisolated func access(to source: AgendaSource) -> AgendaAccess {
        switch EKEventStore.authorizationStatus(for: source.entityType) {
        case .fullAccess, .authorized: .authorized
        case .writeOnly: .writeOnly
        case .denied: .denied
        case .restricted: .restricted
        case .notDetermined: .notDetermined
        @unknown default: .denied
        }
    }

    func requestAccess(to source: AgendaSource) async {
        let requester = EKEventStore()
        switch source {
        case .events: _ = try? await requester.requestFullAccessToEvents()
        case .reminders: _ = try? await requester.requestFullAccessToReminders()
        }
    }

    func reconnect() {
        store = EKEventStore()
    }

    func calendars(of source: AgendaSource) -> [AgendaCalendar] {
        store.calendars(for: source.entityType)
            .map { calendar in
                AgendaCalendar(
                    id: calendar.calendarIdentifier,
                    title: calendar.title,
                    account: calendar.source?.title ?? "",
                    color: Color(nsColor: calendar.color),
                    source: source
                )
            }
            .sorted { ($0.account, $0.title) < ($1.account, $1.title) }
    }

    func items(
        of source: AgendaSource, in interval: DateInterval, hiding calendarIDs: Set<String>
    ) async -> [AgendaItem] {
        let calendars = store.calendars(for: source.entityType).filter { !calendarIDs.contains($0.calendarIdentifier) }
        guard !calendars.isEmpty else { return [] }
        switch source {
        case .events:
            let predicate = store.predicateForEvents(withStart: interval.start, end: interval.end, calendars: calendars)
            return store.events(matching: predicate).compactMap(AgendaItem.init(event:))
        case .reminders:
            let predicate = store.predicateForIncompleteReminders(
                withDueDateStarting: interval.start, ending: interval.end, calendars: calendars
            )
            return await withCheckedContinuation { continuation in
                store.fetchReminders(matching: predicate) { reminders in
                    continuation.resume(returning: (reminders ?? []).compactMap(AgendaItem.init(reminder:)))
                }
            }
        }
    }
}

private extension AgendaSource {
    var entityType: EKEntityType {
        self == .events ? .event : .reminder
    }
}

private extension AgendaItem {
    init?(event: EKEvent) {
        let isDeclined = event.attendees?.contains { $0.isCurrentUser && $0.participantStatus == .declined } ?? false
        guard !isDeclined, event.status != .canceled, let start = event.startDate,
              let end = event.endDate else { return nil }
        self.init(
            id: "\(event.calendarItemIdentifier)@\(start.timeIntervalSinceReferenceDate)",
            source: .events,
            title: event.title ?? "",
            start: start,
            end: max(start, end),
            isAllDay: event.isAllDay,
            isRepeating: event.hasRecurrenceRules || event.isDetached,
            calendarID: event.calendar?.calendarIdentifier ?? "",
            color: Color(nsColor: event.calendar?.color ?? .systemGray),
            location: event.location,
            callURL: VideoCallLink.find(in: [event.url?.absoluteString, event.location, event.notes]),
            externalID: event.calendarItemIdentifier
        )
    }

    init?(reminder: EKReminder) {
        guard let due = reminder.dueDateComponents,
              let date = due.date ?? Calendar.current.date(from: due)
        else { return nil }
        self.init(
            id: reminder.calendarItemIdentifier,
            source: .reminders,
            title: reminder.title ?? "",
            start: date,
            end: date,
            isAllDay: due.hour == nil,
            isRepeating: reminder.hasRecurrenceRules,
            calendarID: reminder.calendar?.calendarIdentifier ?? "",
            color: Color(nsColor: reminder.calendar?.color ?? .systemGray),
            location: nil,
            callURL: nil,
            externalID: reminder.calendarItemIdentifier
        )
    }
}
