import AppKit
import EventKit
import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
final class AgendaController {
    private static let settingsKey = "agenda.settings"

    var settings: AgendaSettings {
        didSet {
            guard settings != oldValue else { return }
            preferences.save(settings, for: Self.settingsKey)
            reload()
        }
    }

    private(set) var eventAccess: AgendaAccess = .notDetermined
    private(set) var reminderAccess: AgendaAccess = .notDetermined
    private(set) var calendars: [AgendaCalendar] = []
    private(set) var grid: MonthGrid
    private(set) var today: Date
    private(set) var selectedDay: Date
    private(set) var items: [AgendaItem] = []
    /// Events of the next two days, whichever month is on screen.
    private var nextEvents: [AgendaItem] = []
    private(set) var dotColors: [Date: [Color]] = [:]
    /// Event shown by the closed island.
    private(set) var highlighted: AgendaItem?
    private(set) var hasHighlightedBegun = false

    let calendar: Calendar
    let locale: Locale

    @ObservationIgnored private let preferences: PreferencesStore
    @ObservationIgnored private let notices: NoticeCenter
    @ObservationIgnored private let island: IslandState
    @ObservationIgnored private let store: any AgendaStore
    @ObservationIgnored private let alarm: any WallClockAlarm
    @ObservationIgnored private let open: (URL) -> Void
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var schedule = UpcomingSchedule(items: [], leadMinutes: 0)
    @ObservationIgnored private var announcedIDs: Set<String> = []
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var isActive = false
    /// A set because a new view can appear before the one it replaces has finished leaving.
    @ObservationIgnored private var visibleViews: Set<UUID> = []
    @ObservationIgnored private(set) var reloadTask: Task<Void, Never>?

    init(
        context: ModuleContext,
        store: any AgendaStore = EventKitStore(),
        alarm: any WallClockAlarm = SystemWallClockAlarm(),
        calendar: Calendar = .autoupdatingCurrent,
        locale: Locale = .autoupdatingCurrent,
        open: @escaping (URL) -> Void = { NSWorkspace.shared.open($0) },
        now: @escaping () -> Date = Date.init
    ) {
        preferences = context.preferences
        notices = context.notices
        island = context.island
        self.store = store
        self.alarm = alarm
        self.calendar = calendar
        self.locale = locale
        self.open = open
        self.now = now
        settings = context.preferences.load(for: Self.settingsKey) ?? AgendaSettings()
        let today = calendar.startOfDay(for: now())
        self.today = today
        selectedDay = today
        grid = MonthGrid(containing: today, calendar: calendar)
    }

    // MARK: Lifecycle

    func activate() {
        isActive = true
        observe(.EKEventStoreChanged) { $0.reload(after: .milliseconds(400)) }
        observe(NSApplication.didBecomeActiveNotification) { $0.reload() }
        observe(.NSCalendarDayChanged) { $0.resetDates() }
        observe(.NSSystemTimeZoneDidChange) { $0.resetDates() }
        observe(NSLocale.currentLocaleDidChangeNotification) { $0.resetDates() }
        resetDates()
    }

    func deactivate() {
        isActive = false
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        reloadTask?.cancel()
        alarm.cancel()
        highlighted = nil
    }

    func viewAppeared(_ id: UUID) {
        visibleViews.insert(id)
        reload()
    }

    func viewDisappeared(_ id: UUID) {
        visibleViews.remove(id)
    }

    // MARK: Navigation

    func select(_ day: Date) {
        selectedDay = day
        if !calendar.isDate(day, equalTo: grid.month, toGranularity: .month) { showMonth(containing: day) }
    }

    func moveMonth(by offset: Int) {
        guard let month = calendar.date(byAdding: .month, value: offset, to: grid.month) else { return }
        select(calendar.isDate(today, equalTo: month, toGranularity: .month) ? today : month)
    }

    func selectToday() {
        select(today)
    }

    var selectedItems: [AgendaItem] {
        AgendaDay.items(on: selectedDay, from: items, calendar: calendar)
    }

    /// What is left of today, and tomorrow.
    func upcoming(at date: Date) -> [AgendaItem] {
        guard let limit = calendar.date(byAdding: .day, value: 2, to: calendar.startOfDay(for: date)) else { return [] }
        return nextEvents
            .filter { $0.end > date && $0.start < limit }
            .sorted { ($0.start, $0.title) < ($1.start, $1.title) }
    }

    // MARK: Actions

    func requestAccess(to source: AgendaSource) async {
        let previous = store.access(to: source)
        if previous == .notDetermined || previous == .writeOnly {
            await store.requestAccess(to: source)
        }
        let current = store.access(to: source)
        if current == .authorized {
            if source == .reminders { settings.showsReminders = true }
        } else if previous != .notDetermined, let url = AgendaLinks.privacySettings(for: source) {
            open(url)
        }
        reload()
        await reloadTask?.value
    }

    func show(_ item: AgendaItem) {
        guard let url = AgendaLinks.item(item, calendar: calendar) else { return }
        open(url)
        island.collapse()
    }

    func joinCall(of item: AgendaItem) {
        guard let url = item.callURL else { return }
        open(url)
        island.collapse()
    }

    // MARK: Loading

    private func reload(after delay: Duration = .zero) {
        reloadTask?.cancel()
        guard isActive else { return }
        reloadTask = Task {
            if delay > .zero { try? await Task.sleep(for: delay) }
            guard !Task.isCancelled else { return }
            await load()
        }
    }

    private func load() async {
        await refreshAccess()
        guard eventAccess == .authorized else {
            calendars = []
            setItems([])
            return setUpcoming([])
        }
        var sources = [AgendaSource.events]
        if reminderAccess == .authorized { sources.append(.reminders) }
        var calendars: [AgendaCalendar] = []
        for source in sources { calendars += await store.calendars(of: source) }

        let start = now()
        let upcoming = await store.items(
            of: .events, in: DateInterval(start: start, duration: 172_800), hiding: settings.hiddenCalendarIDs
        )
        guard !Task.isCancelled else { return }
        self.calendars = calendars
        setUpcoming(upcoming)

        guard !visibleViews.isEmpty else { return }
        if !settings.showsReminders { sources.removeAll { $0 == .reminders } }
        var items: [AgendaItem] = []
        for source in sources {
            items += await store.items(of: source, in: grid.interval, hiding: settings.hiddenCalendarIDs)
        }
        guard !Task.isCancelled else { return }
        setItems(items)
    }

    private func refreshAccess() async {
        let events = store.access(to: .events)
        let reminders = store.access(to: .reminders)
        let isNewlyAuthorized = (events == .authorized && eventAccess != .authorized)
            || (reminders == .authorized && reminderAccess != .authorized)
        eventAccess = events
        reminderAccess = reminders
        if isNewlyAuthorized { await store.reconnect() }
    }

    private func setItems(_ items: [AgendaItem]) {
        self.items = items
        dotColors = grid.days.reduce(into: [:]) { result, day in
            var colors: [Color] = []
            for item in AgendaDay.items(on: day, from: items, calendar: calendar) where !colors.contains(item.color) {
                colors.append(item.color)
            }
            result[day] = Array(colors.prefix(3))
        }
    }

    private func showMonth(containing day: Date) {
        grid = MonthGrid(containing: day, calendar: calendar)
        reload()
    }

    private func resetDates() {
        let wasOnToday = selectedDay == today
        today = calendar.startOfDay(for: now())
        selectedDay = wasOnToday ? today : calendar.startOfDay(for: selectedDay)
        showMonth(containing: selectedDay)
    }

    // MARK: Upcoming events

    private func setUpcoming(_ items: [AgendaItem]) {
        nextEvents = items
        schedule = UpcomingSchedule(items: items, leadMinutes: settings.leadMinutes)
        announcedIDs.formIntersection(items.map(\.id))
        evaluateSchedule()
    }

    private func evaluateSchedule() {
        guard isActive else { return }
        let date = now()
        highlighted = schedule.highlighted(at: date)
        hasHighlightedBegun = highlighted.map { $0.start <= date } ?? false
        if settings.postsNotices {
            for event in schedule.needingNotice(at: date) where announcedIDs.insert(event.id).inserted {
                notices.post(notice(for: event, at: date))
            }
        }
        guard let next = schedule.nextChange(after: date) else { return alarm.cancel() }
        alarm.schedule(at: next) { [weak self] in self?.evaluateSchedule() }
    }

    private func notice(for event: AgendaItem, at date: Date) -> Notice {
        let time = AgendaFormat.time(event.start, calendar: calendar, locale: locale)
        let countdown = AgendaFormat.countdown(to: event.start, from: date, locale: locale)
        return Notice(
            symbolName: event.callURL == nil ? "calendar" : "video.fill",
            title: event.displayTitle,
            detail: countdown.map { String(localized: "In \($0), at \(time)") } ?? String(localized: "Starting now"),
            tint: event.color,
            duration: 6,
            replacementKey: "agenda.\(event.id)"
        )
    }

    private func observe(_ name: Notification.Name, action: @escaping @MainActor (AgendaController) -> Void) {
        observers
            .append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    if let self { action(self) }
                }
            })
    }
}
