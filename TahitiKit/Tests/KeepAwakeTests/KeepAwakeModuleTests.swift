@testable import KeepAwake
import XCTest

@MainActor
final class KeepAwakeModuleTests: XCTestCase {
    func testToggleHoldsAndReleasesAssertion() {
        let harness = Harness()
        let module = harness.makeActiveModule()
        XCTAssertNil(module.liveActivity)

        module.controller.toggle()
        XCTAssertTrue(harness.assertions.isHeld)
        XCTAssertFalse(harness.assertions.keepsDisplayOn)
        XCTAssertEqual(module.liveActivity?.priority, .ambient)
        XCTAssertEqual(harness.context.notices.current?.title, "Keep Awake on")

        module.controller.toggle()
        XCTAssertFalse(harness.assertions.isHeld)
        XCTAssertNil(module.liveActivity)
        XCTAssertEqual(harness.context.notices.current?.title, "Keep Awake off")
    }

    func testDurationEndsOnTime() {
        let harness = Harness()
        let controller = harness.makeActiveModule().controller
        controller.start(.duration(600))
        harness.clock.advance(by: 599)
        XCTAssertNotNil(controller.session)
        harness.clock.advance(by: 1)
        XCTAssertNil(controller.session)
        XCTAssertFalse(harness.assertions.isHeld)
    }

    func testSessionThatExpiredDuringSleepEndsOnWake() {
        let harness = Harness()
        let controller = harness.makeActiveModule().controller
        controller.start(.duration(600))
        harness.clock.sleepAndWake(for: 300)
        XCTAssertNotNil(controller.session)
        harness.clock.sleepAndWake(for: 400)
        XCTAssertNil(controller.session)
    }

    func testClockChangeKeepsDurationButMovesClockTime() {
        let harness = Harness()
        let controller = harness.makeActiveModule().controller
        controller.start(.duration(600))
        harness.clock.setClock(forwardBy: 3600)
        XCTAssertEqual(controller.session?.endDate, harness.clock.now + 600)
        XCTAssertEqual(harness.clock.deadline, harness.clock.now + 600)

        controller.start(.until(harness.clock.now + 600))
        harness.clock.setClock(forwardBy: 3600)
        XCTAssertNil(controller.session)
    }

    func testEndsWhenLastChosenAppQuits() {
        let harness = Harness()
        harness.apps.runningApps = [.finder, .safari, .terminal]
        let controller = harness.makeActiveModule().controller
        controller.start(.whileRunning([.safari, .terminal]))
        harness.apps.change(to: [.finder, .terminal])
        XCTAssertNotNil(controller.session)
        harness.apps.change(to: [.finder])
        XCTAssertNil(controller.session)
    }

    func testAppThatHidesItsDockIconStillCounts() {
        let harness = Harness()
        harness.apps.runningApps = [.finder, .safari]
        let controller = harness.makeActiveModule().controller
        controller.start(.whileRunning([.safari]))
        harness.apps.hiddenIDs = [RunningApp.safari.id]
        harness.apps.change(to: [.finder])
        XCTAssertNotNil(controller.session)
        harness.apps.hiddenIDs = []
        harness.apps.change(to: [.finder])
        XCTAssertNil(controller.session)
    }

    func testLowBatteryEndsAndRefusesSessionsOnlyOnBattery() {
        let harness = Harness()
        var settings = AwakeSettings()
        settings.batteryThreshold = 20
        let controller = harness.makeActiveModule(settings).controller
        controller.start(.indefinite)
        harness.power.change(to: PowerStatus(level: 20, isOnBattery: true))
        XCTAssertNotNil(controller.session)
        harness.power.change(to: PowerStatus(level: 19, isOnBattery: true))
        XCTAssertNil(controller.session)
        controller.start(.indefinite)
        XCTAssertNil(controller.session)

        harness.power.change(to: PowerStatus(level: 19, isOnBattery: false))
        controller.start(.indefinite)
        XCTAssertNotNil(controller.session)
    }

    func testPowerAdapterStartsAndEndsItsOwnSession() {
        let harness = Harness()
        var settings = AwakeSettings()
        settings.startsOnPowerAdapter = true
        let controller = harness.makeActiveModule(settings).controller
        XCTAssertNil(controller.session)
        harness.power.change(to: PowerStatus(level: 80, isOnBattery: false))
        XCTAssertEqual(controller.session?.origin, .powerAdapter)
        harness.power.change(to: PowerStatus(level: 80, isOnBattery: true))
        XCTAssertNil(controller.session)

        controller.start(.indefinite)
        harness.power.change(to: PowerStatus(level: 81, isOnBattery: false))
        harness.power.change(to: PowerStatus(level: 81, isOnBattery: true))
        XCTAssertEqual(controller.session?.origin, .user)
    }

    func testStoppingOnAdapterStaysOffUntilReconnected() {
        let harness = Harness()
        harness.power.status = PowerStatus(level: 80, isOnBattery: false)
        var settings = AwakeSettings()
        settings.startsOnPowerAdapter = true
        let controller = harness.makeActiveModule(settings).controller
        XCTAssertNotNil(controller.session)
        controller.toggle()
        harness.power.change(to: PowerStatus(level: 81, isOnBattery: false))
        XCTAssertNil(controller.session)
    }

    func testStartsAtLaunchWithDefaultDuration() {
        let harness = Harness()
        var settings = AwakeSettings()
        settings.startsAtLaunch = true
        settings.defaultDuration = 1800
        let controller = harness.makeActiveModule(settings).controller
        XCTAssertEqual(controller.session?.plan, .duration(1800))
        XCTAssertEqual(controller.session?.origin, .launch)
    }

    func testDisplayOptionAppliesToRunningSessionAndPersists() {
        let harness = Harness()
        let module = harness.makeActiveModule()
        module.controller.toggle()
        module.settings.keepsDisplayOn = true
        XCTAssertTrue(harness.assertions.keepsDisplayOn)
        let saved = harness.context.preferences.load(AwakeSettings.self, for: KeepAwakeModule.settingsKey)
        XCTAssertEqual(saved, module.settings)
    }

    func testRejectedAssertionIsReported() {
        let harness = Harness()
        harness.assertions.succeeds = false
        let controller = harness.makeActiveModule().controller
        controller.toggle()
        XCTAssertNil(controller.session)
        XCTAssertEqual(harness.context.notices.current?.title, "Couldn’t keep your Mac awake")
    }

    func testDeactivateReleasesEverything() {
        let harness = Harness()
        let module = harness.makeActiveModule()
        module.controller.start(.duration(600))
        module.deactivate()
        XCTAssertNil(module.controller.session)
        XCTAssertFalse(harness.assertions.isHeld)
        XCTAssertNil(harness.clock.deadline)
        XCTAssertTrue(harness.sleepSetting.requests.isEmpty)
    }
}
