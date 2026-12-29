@testable import Agenda
import Foundation
import SwiftUI
import TahitiCore
import TahitiUI

func testCalendar(_ zone: String = "America/Mexico_City", firstWeekday: Int = 2) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
    calendar.firstWeekday = firstWeekday
    calendar.locale = Locale(identifier: "en_US")
    return calendar
}

func item(
    _ title: String,
    start: Date,
    minutes: Double = 30,
    isAllDay: Bool = false,
    source: AgendaSource = .events,
    color: Color = .blue,
    location: String? = nil,
    callURL: URL? = nil,
    isRepeating: Bool = false
) -> AgendaItem {
    AgendaItem(
        id: "\(title)@\(start.timeIntervalSinceReferenceDate)",
        source: source,
        title: title,
        start: start,
        end: start + minutes * 60,
        isAllDay: isAllDay,
        isRepeating: isRepeating,
        calendarID: "work",
        color: color,
        location: location,
        callURL: callURL,
        externalID: "ID-1"
    )
}

@MainActor
final class FakeAgendaStore: AgendaStore {
    nonisolated(unsafe) var access: [AgendaSource: AgendaAccess] = [.events: .authorized, .reminders: .notDetermined]
    var accessAfterRequest = AgendaAccess.authorized
    var items: [AgendaItem] = []
    var calendars: [AgendaCalendar] = []
    private(set) var requests: [AgendaSource] = []
    private(set) var reconnectCount = 0

    nonisolated func access(to source: AgendaSource) -> AgendaAccess { access[source] ?? .notDetermined }

    func requestAccess(to source: AgendaSource) async {
        requests.append(source)
        access[source] = accessAfterRequest
    }

    func reconnect() async { reconnectCount += 1 }

    func calendars(of source: AgendaSource) async -> [AgendaCalendar] { calendars.filter { $0.source == source } }

    func items(of source: AgendaSource, in interval: DateInterval, hiding hidden: Set<String>) async -> [AgendaItem] {
        items.filter { $0.source == source && $0.overlaps(interval) && !hidden.contains($0.calendarID) }
    }
}

@MainActor
final class FakeAgendaAlarm: WallClockAlarm {
    private(set) var date: Date?
    private var action: (@MainActor () -> Void)?

    func schedule(at date: Date, action: @escaping @MainActor () -> Void) {
        self.date = date
        self.action = action
    }

    func cancel() {
        date = nil
        action = nil
    }

    func fire() { action?() }
}
