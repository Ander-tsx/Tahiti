import Foundation
import Observation
import TahitiCore
import TahitiUI

@MainActor
@Observable
final class FocusController {
    private enum Key {
        static let settings = "focus.settings"
        static let timer = "focus.timer"
        static let log = "focus.log"
    }

    var settings: FocusSettings {
        didSet {
            guard settings != oldValue else { return }
            preferences.save(settings, for: Key.settings)
            let isLengthChanged = settings.minutes(for: timer.phase) != oldValue.minutes(for: timer.phase)
            if timer.isIdle, isLengthChanged { update { $0.resetPhase(settings: settings) } }
        }
    }

    private(set) var timer: FocusTimer
    private(set) var log: FocusLog
    /// Phase that ended during sleep or while the app was closed, until the user acts.
    private(set) var phaseFinishedAway: FocusPhase?
    private(set) var areNotificationsDenied = false

    @ObservationIgnored private let preferences: PreferencesStore
    @ObservationIgnored private let notices: NoticeCenter
    @ObservationIgnored private let alarm: any WallClockAlarm
    @ObservationIgnored private let alerter: any FocusAlerter
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var isActive = false

    init(
        context: ModuleContext,
        alarm: any WallClockAlarm = SystemWallClockAlarm(),
        alerter: any FocusAlerter = SystemFocusAlerter(),
        calendar: Calendar = .autoupdatingCurrent,
        now: @escaping () -> Date = Date.init
    ) {
        preferences = context.preferences
        notices = context.notices
        self.alarm = alarm
        self.alerter = alerter
        self.calendar = calendar
        self.now = now
        let settings = context.preferences.load(FocusSettings.self, for: Key.settings) ?? FocusSettings()
        self.settings = settings
        timer = context.preferences.load(for: Key.timer) ?? FocusTimer(settings: settings)
        log = context.preferences.load(for: Key.log) ?? FocusLog()
    }

    func activate() {
        isActive = true
        checkCompletion()
        scheduleAlarm()
    }

    func deactivate() {
        isActive = false
        alarm.cancel()
    }

    var canReset: Bool { timer != FocusTimer(settings: settings) }

    func focusedToday(at date: Date) -> TimeInterval {
        var log = log
        if let interval = timer.focusedInterval(at: date) { log.add(interval, calendar: calendar) }
        return log.total(on: date, calendar: calendar)
    }

    func toggle() {
        let date = now()
        phaseFinishedAway = nil
        if timer.endDate == nil {
            update { $0.start(at: date) }
        } else {
            recordFocus(until: date)
            update { $0.pause(at: date) }
        }
    }

    func skip() {
        let date = now()
        phaseFinishedAway = nil
        recordFocus(until: date)
        update { $0.skip(at: date, settings: settings) }
    }

    /// Restarts the current phase, or the whole cycle when the phase has not begun.
    func reset() {
        phaseFinishedAway = nil
        recordFocus(until: now())
        let fresh = FocusTimer(settings: settings)
        update { timer in
            let previous = timer
            timer.resetPhase(settings: settings)
            if timer == previous { timer = fresh }
        }
    }

    func addFiveMinutes() {
        update { $0.extend(by: 300) }
    }

    func setNotifications(_ isOn: Bool) async {
        guard isOn else {
            settings.sendsNotifications = false
            return
        }
        let isAllowed = await alerter.requestNotificationPermission()
        areNotificationsDenied = !isAllowed
        settings.sendsNotifications = isAllowed
    }

    func setSound(_ sound: FocusSound?) {
        settings.sound = sound
        if let sound { alerter.play(sound) }
    }

    private func checkCompletion() {
        let date = now()
        let interval = timer.focusedInterval(at: date)
        var updated = timer
        guard let completion = updated.finishIfDue(at: date, settings: settings) else { return }
        if let interval { record(interval) }
        update { $0 = updated }
        announce(completion)
    }

    private func announce(_ completion: FocusTimer.Completion) {
        phaseFinishedAway = completion.wasAway ? completion.phase : nil
        let title = completion.phase.finishedTitle
        let detail = completion.wasAway
            ? String(localized: "While you were away")
            : timer.phase.upNextText(minutes: settings.minutes(for: timer.phase), isRunning: !timer.isIdle)
        notices.post(Notice(
            symbolName: completion.phase.symbolName,
            title: title,
            detail: detail,
            tint: completion.phase.tint,
            duration: 5,
            replacementKey: "focus.phase"
        ))
        if let sound = settings.sound { alerter.play(sound) }
        if settings.sendsNotifications { alerter.notify(title: title, body: detail) }
    }

    private func recordFocus(until date: Date) {
        if let interval = timer.focusedInterval(at: date) { record(interval) }
    }

    private func record(_ interval: DateInterval) {
        log.add(interval, calendar: calendar)
        preferences.save(log, for: Key.log)
    }

    private func update(_ change: (inout FocusTimer) -> Void) {
        change(&timer)
        preferences.save(timer, for: Key.timer)
        scheduleAlarm()
    }

    private func scheduleAlarm() {
        guard isActive, let endDate = timer.endDate else { return alarm.cancel() }
        alarm.schedule(at: endDate) { [weak self] in
            self?.alarmFired()
        }
    }

    private func alarmFired() {
        let previous = timer
        checkCompletion()
        if timer == previous { scheduleAlarm() }
    }
}
