@testable import Agenda
import EventKit
import SwiftUI
import TahitiCore
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
final class AgendaModuleTests: XCTestCase {
    private let calendar = testCalendar()
    private lazy var midnight = calendar.startOfDay(for: .now)
    private lazy var now = midnight + 10 * 3600
    private let store = FakeAgendaStore()
    private let alarm = FakeAgendaAlarm()
    private var opened: [URL] = []
    private lazy var context = ModuleContext(
        preferences: PreferencesStore(defaults: MemoryDefaults()),
        notices: NoticeCenter(),
        hotKeys: HotKeyCenter(),
        island: IslandState(),
        storageDirectory: FileManager.default.temporaryDirectory
    )

    private func makeController(locale: String = "en_US") -> AgendaController {
        AgendaController(
            context: context,
            store: store,
            alarm: alarm,
            calendar: calendar,
            locale: Locale(identifier: locale),
            open: { [unowned self] in opened.append($0) },
            now: { [unowned self] in now }
        )
    }

    private func activated() async -> AgendaController {
        let controller = makeController()
        controller.activate()
        controller.viewAppeared(UUID())
        await controller.reloadTask?.value
        return controller
    }

    func testActivationNeverRequestsAccess() async {
        store.access[.events] = .notDetermined
        let controller = await activated()
        XCTAssertEqual(controller.eventAccess, .notDetermined)
        XCTAssertEqual(store.requests, [])
        await controller.requestAccess(to: .events)
        XCTAssertEqual(store.requests, [.events])
        XCTAssertEqual(controller.eventAccess, .authorized)
        XCTAssertEqual(store.reconnectCount, 1)
        XCTAssertEqual(opened, [])
        controller.deactivate()
    }

    func testDeniedAccessOpensTheRightPane() async {
        store.access[.events] = .denied
        store.access[.reminders] = .denied
        let controller = await activated()
        await controller.requestAccess(to: .events)
        await controller.requestAccess(to: .reminders)
        XCTAssertEqual(store.requests, [])
        XCTAssertEqual(
            opened.map { $0.absoluteString.split(separator: "?").last },
            ["Privacy_Calendars", "Privacy_Reminders"]
        )
        controller.deactivate()
    }

    func testUpcomingEventIsAnnouncedOnceThenCleared() async {
        let event = item("Review", start: now + 1200)
        store.items = [event]
        let controller = await activated()
        XCTAssertNil(controller.highlighted)
        XCTAssertEqual(alarm.date, now + 600)

        now += 600
        alarm.fire()
        XCTAssertEqual(controller.highlighted, event)
        XCTAssertEqual(context.notices.current?.title, "Review")
        context.notices.dismiss()

        controller.viewAppeared(UUID())
        await controller.reloadTask?.value
        XCTAssertNil(context.notices.current)

        now += 600
        alarm.fire()
        XCTAssertTrue(controller.hasHighlightedBegun)
        now += 300
        alarm.fire()
        XCTAssertNil(controller.highlighted)
        XCTAssertNil(alarm.date)
        controller.deactivate()
    }

    func testStoreChangesReloadAndDeactivationStops() async {
        let controller = await activated()
        XCTAssertTrue(controller.items.isEmpty)
        store.items = [item("New", start: now + 7200)]
        NotificationCenter.default.post(name: .EKEventStoreChanged, object: nil)
        await controller.reloadTask?.value
        XCTAssertEqual(controller.selectedItems.map(\.title), ["New"])
        XCTAssertNotNil(alarm.date)
        controller.deactivate()
        XCTAssertNil(alarm.date)
        store.items = []
        NotificationCenter.default.post(name: .EKEventStoreChanged, object: nil)
        await controller.reloadTask?.value
        XCTAssertEqual(controller.items.count, 1)
    }

    func testOverlappingViewsKeepTheAgendaCurrent() async {
        let first = UUID()
        let controller = makeController()
        controller.activate()
        controller.viewAppeared(first)
        controller.viewAppeared(UUID())
        controller.viewDisappeared(first)
        store.items = [item("Late addition", start: now)]
        controller.settings.leadMinutes = 15
        await controller.reloadTask?.value
        XCTAssertEqual(controller.items.map(\.title), ["Late addition"])
    }

    func testHiddenCalendarsPersistAndFilter() async {
        store.items = [item("Hidden", start: now + 60)]
        let controller = await activated()
        XCTAssertEqual(controller.items.count, 1)
        controller.settings.hiddenCalendarIDs = ["work"]
        await controller.reloadTask?.value
        XCTAssertTrue(controller.items.isEmpty)
        XCTAssertNil(controller.highlighted)
        XCTAssertEqual(makeController().settings.hiddenCalendarIDs, ["work"])
        controller.deactivate()
    }

    func testDayChangeMovesTodayButKeepsAnotherSelection() async throws {
        let controller = await activated()
        now += 86400
        NotificationCenter.default.post(name: .NSCalendarDayChanged, object: nil)
        XCTAssertEqual(controller.selectedDay, calendar.startOfDay(for: now))
        let other = try XCTUnwrap(calendar.date(byAdding: .day, value: 3, to: controller.today))
        controller.select(other)
        now += 86400
        NotificationCenter.default.post(name: .NSCalendarDayChanged, object: nil)
        XCTAssertEqual(controller.selectedDay, other)
        XCTAssertEqual(controller.today, calendar.startOfDay(for: now))
        controller.deactivate()
    }

    func testJoiningOpensTheCallAndClosesTheIsland() async throws {
        let url = try XCTUnwrap(URL(string: "https://meet.google.com/abc"))
        let controller = await activated()
        context.island.expand()
        controller.joinCall(of: item("Call", start: now, callURL: url))
        XCTAssertEqual(opened, [url])
        XCTAssertFalse(context.island.isExpanded)
        controller.deactivate()
    }

    func testSnapshots() async throws {
        let size = IslandMetrics.contentSize
        for (access, name) in [
            (AgendaAccess.notDetermined, "undetermined"), (.denied, "denied"), (.writeOnly, "write-only"),
        ] {
            store.access[.events] = access
            let controller = await activated()
            try snapshot(AgendaView(controller: controller), size: size, name: "agenda-\(name)")
            controller.deactivate()
        }

        store.access = [.events: .authorized, .reminders: .authorized]
        let empty = await activated()
        try snapshot(AgendaView(controller: empty), size: size, name: "agenda-empty")
        empty.deactivate()

        now = .now
        let call = URL(string: "https://meet.google.com/abc")
        store.items = [
            item("Independence Day", start: calendar.startOfDay(for: now), minutes: 1439, isAllDay: true, color: .red),
            item("Standup", start: now - 7200, color: .orange),
            item("Design review", start: now - 600, minutes: 60, location: "Room 4", callURL: call),
            item("Lunch with Ana", start: now + 540, minutes: 45, color: .green, location: "Café Central"),
            item("Buy tickets", start: now + 5400, minutes: 0, source: .reminders, color: .purple),
            item("Trip", start: now + 86400 * 2, minutes: 4000, isAllDay: true, color: .green),
        ]
        store.calendars = [
            AgendaCalendar(id: "work", title: "Work", account: "iCloud", color: .blue, source: .events),
            AgendaCalendar(id: "home", title: "Home", account: "iCloud", color: .green, source: .events),
            AgendaCalendar(id: "list", title: "Groceries", account: "iCloud", color: .purple, source: .reminders),
        ]
        let full = makeController(locale: "en_GB")
        full.settings.showsReminders = true
        full.activate()
        full.viewAppeared(UUID())
        await full.reloadTask?.value
        let module = AgendaModule(controller: full)
        try snapshot(module.makeContentView(), size: size, name: "agenda-full")
        try snapshotFitted(module, name: "agenda")
        try snapshotWidgets(module, name: "agenda")
        let activity = try XCTUnwrap(module.liveActivity)
        let row = HStack { activity.leading; Spacer(); activity.trailing }.padding(8)
        try snapshot(row, size: CGSize(width: 260, height: 34), name: "agenda-activity")
        let settings = try XCTUnwrap(module.makeSettingsView())
        try snapshot(settings, size: CGSize(width: 520, height: 520), name: "agenda-settings", background: .clear)
        full.deactivate()
    }
}
