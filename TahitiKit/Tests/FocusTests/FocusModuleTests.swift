@testable import Focus
import SwiftUI
import TahitiCore
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
final class FocusModuleTests: XCTestCase {
    private final class FakeAlarm: WallClockAlarm {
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

    private final class FakeAlerter: FocusAlerter {
        var isAllowed = false
        private(set) var sounds: [FocusSound] = []
        private(set) var notifications: [String] = []
        private(set) var requestCount = 0

        func play(_ sound: FocusSound) { sounds.append(sound) }

        func requestNotificationPermission() async -> Bool {
            requestCount += 1
            return isAllowed
        }

        func notify(title: String, body _: String) { notifications.append(title) }
    }

    private var now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let alarm = FakeAlarm()
    private let alerter = FakeAlerter()
    private lazy var context = ModuleContext(
        preferences: PreferencesStore(defaults: MemoryDefaults()),
        notices: NoticeCenter(),
        hotKeys: HotKeyCenter(),
        island: IslandState(),
        storageDirectory: FileManager.default.temporaryDirectory
    )

    private func makeController() -> FocusController {
        FocusController(
            context: context,
            alarm: alarm,
            alerter: alerter,
            calendar: Calendar(identifier: .gregorian),
            now: { [unowned self] in now }
        )
    }

    func testCompletionStartsTheBreakAndAnnouncesIt() {
        let controller = makeController()
        controller.activate()
        controller.toggle()
        now += 1500
        alarm.fire()
        XCTAssertEqual(controller.timer.phase, .shortBreak)
        XCTAssertEqual(alarm.date, now + 300)
        XCTAssertEqual(controller.focusedToday(at: now), 1500)
        XCTAssertEqual(alerter.sounds, [.glass])
        XCTAssertEqual(alerter.notifications, [])
        XCTAssertNotNil(context.notices.current)
    }

    func testEarlyAlarmIsScheduledAgain() {
        let controller = makeController()
        controller.activate()
        controller.toggle()
        let end = alarm.date
        now += 10
        alarm.fire()
        XCTAssertEqual(alarm.date, end)
        XCTAssertEqual(controller.timer.phase, .focus)
    }

    func testRelaunchRestoresARunningSession() {
        let first = makeController()
        first.activate()
        first.toggle()
        first.deactivate()
        XCTAssertNil(alarm.date)
        now += 600
        let second = makeController()
        second.activate()
        XCTAssertEqual(second.timer.remaining(at: now), 900)
        XCTAssertEqual(alarm.date, now + 900)
    }

    func testRelaunchAfterTheEndReportsItOnce() {
        let first = makeController()
        first.activate()
        first.toggle()
        first.deactivate()
        now += 6000
        let second = makeController()
        second.activate()
        XCTAssertEqual(second.phaseFinishedAway, .focus)
        XCTAssertTrue(second.timer.isIdle)
        XCTAssertNil(alarm.date)
        XCTAssertEqual(second.focusedToday(at: now), 1500)
        second.toggle()
        XCTAssertNil(second.phaseFinishedAway)
    }

    func testFocusTotalIsNotCountedTwice() {
        let controller = makeController()
        controller.activate()
        controller.toggle()
        now += 100
        controller.addFiveMinutes()
        controller.toggle()
        now += 1000
        controller.toggle()
        now += 50
        controller.reset()
        XCTAssertEqual(controller.focusedToday(at: now), 150)
        XCTAssertEqual(controller.timer.remaining(at: now), 1500)
    }

    func testResetFromIdleRestartsTheCycle() {
        let controller = makeController()
        controller.skip()
        XCTAssertTrue(controller.canReset)
        controller.reset()
        XCTAssertEqual(controller.timer.phase, .focus)
        XCTAssertFalse(controller.canReset)
    }

    func testSettingsPersistAndOnlyChangeIdleTimers() {
        let controller = makeController()
        controller.settings.focusMinutes = 50
        XCTAssertEqual(controller.timer.duration, 3000)
        controller.toggle()
        controller.settings.focusMinutes = 10
        XCTAssertEqual(controller.timer.duration, 3000)
        XCTAssertEqual(makeController().settings.focusMinutes, 10)
    }

    func testUnrelatedSettingsKeepAnExtendedPhase() {
        let controller = makeController()
        controller.addFiveMinutes()
        controller.settings.sound = nil
        XCTAssertEqual(controller.timer.duration, 1800)
        controller.settings.focusMinutes = 50
        XCTAssertEqual(controller.timer.duration, 3000)
    }

    func testNotificationsNeedPermission() async {
        let controller = makeController()
        await controller.setNotifications(true)
        XCTAssertFalse(controller.settings.sendsNotifications)
        XCTAssertTrue(controller.areNotificationsDenied)
        alerter.isAllowed = true
        await controller.setNotifications(true)
        XCTAssertTrue(controller.settings.sendsNotifications)
        XCTAssertFalse(controller.areNotificationsDenied)
        XCTAssertEqual(alerter.requestCount, 2)
    }

    func testSystemNotificationsAreSafeWithoutAnAppBundle() async {
        let alerter = SystemFocusAlerter()
        let isAllowed = await alerter.requestNotificationPermission()
        XCTAssertFalse(isAllowed)
        alerter.notify(title: "Title", body: "Body")
    }

    func testLiveActivityFollowsTheTimer() {
        let controller = makeController()
        let module = FocusModule(controller: controller)
        XCTAssertNil(module.liveActivity)
        controller.toggle()
        XCTAssertEqual(module.liveActivity?.priority, .timeSensitive)
        controller.toggle()
        XCTAssertEqual(module.liveActivity?.priority, .ambient)
    }

    func testSystemAlarmFires() async {
        let alarm = SystemWallClockAlarm()
        let fired = expectation(description: "fired")
        alarm.schedule(at: .now + 0.05) { fired.fulfill() }
        await fulfillment(of: [fired], timeout: 2)
        alarm.cancel()
    }

    func testSnapshots() throws {
        now = .now
        let controller = makeController()
        let module = FocusModule(controller: controller)
        let size = IslandMetrics.contentSize
        try snapshot(module.makeContentView(), size: size, name: "focus-idle")
        controller.toggle()
        now += 1500
        controller.activate()
        alarm.fire()
        controller.skip()
        now = .now - 640
        controller.toggle()
        now = .now
        try snapshot(module.makeContentView(), size: size, name: "focus-running")
        try snapshotFitted(module, name: "focus")
        try snapshotWidgets(module, name: "focus")
        let activity = try XCTUnwrap(module.liveActivity)
        let row = HStack { activity.leading; Spacer(); activity.trailing }.padding(8)
        try snapshot(row, size: CGSize(width: 260, height: 34), name: "focus-activity")
        now += 9000
        alarm.fire()
        try snapshot(module.makeContentView(), size: size, name: "focus-away")
        let settings = try XCTUnwrap(module.makeSettingsView())
        try snapshot(settings, size: CGSize(width: 520, height: 520), name: "focus-settings", background: .clear)
    }
}
