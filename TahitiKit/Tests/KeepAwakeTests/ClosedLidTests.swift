@testable import KeepAwake
import XCTest

@MainActor
final class ClosedLidTests: XCTestCase {
    private var lidSettings: AwakeSettings {
        var settings = AwakeSettings()
        settings.allowsClosedLid = true
        settings.endsOnLowBattery = false
        return settings
    }

    func testNothingPrivilegedRunsUntilAsked() {
        let harness = Harness()
        let controller = harness.makeActiveModule(lidSettings).controller
        controller.toggle()
        controller.toggle()
        XCTAssertTrue(harness.sleepSetting.requests.isEmpty)
    }

    func testEnableMarksAndSessionEndRestores() {
        let harness = Harness()
        let controller = harness.makeActiveModule(lidSettings).controller
        controller.toggleClosedLid()
        XCTAssertNotNil(controller.session)
        XCTAssertTrue(controller.closedLid.isEngaged)
        XCTAssertTrue(harness.hasMarker)

        controller.toggle()
        XCTAssertEqual(harness.sleepSetting.requests, [true, false])
        XCTAssertEqual(harness.sleepSetting.isSleepDisabled, false)
        XCTAssertFalse(harness.hasMarker)
    }

    func testCancelledEnableLeavesNoMarker() {
        let harness = Harness()
        harness.sleepSetting.outcome = .cancelled
        let controller = harness.makeActiveModule(lidSettings).controller
        controller.toggleClosedLid()
        XCTAssertFalse(controller.closedLid.isEngaged)
        XCTAssertFalse(controller.closedLid.isPending)
        XCTAssertFalse(harness.hasMarker)
        XCTAssertNotNil(controller.session)
    }

    func testCancelledRestoreKeepsWarningUntilApproved() {
        let harness = Harness()
        let module = harness.makeActiveModule(lidSettings)
        module.controller.toggleClosedLid()
        harness.sleepSetting.outcome = .cancelled
        module.controller.toggle()
        XCTAssertTrue(module.controller.needsSleepRestored)
        XCTAssertTrue(harness.hasMarker)
        XCTAssertEqual(module.liveActivity?.priority, .ongoing)
        XCTAssertEqual(harness.context.notices.current?.title, "Sleep is still disabled")

        harness.sleepSetting.outcome = .done
        module.controller.closedLid.restore()
        XCTAssertNil(module.liveActivity)
        XCTAssertFalse(harness.hasMarker)
    }

    func testNextLaunchAfterCrashWarnsWithoutPrompting() {
        let harness = Harness()
        harness.setMarker()
        harness.sleepSetting.isSleepDisabled = true
        let module = harness.makeActiveModule(lidSettings)
        XCTAssertTrue(module.controller.needsSleepRestored)
        XCTAssertEqual(harness.context.notices.current?.title, "Sleep is still disabled")
        XCTAssertTrue(harness.sleepSetting.requests.isEmpty)
    }

    func testStaleMarkerIsClearedAtLaunch() {
        let harness = Harness()
        harness.setMarker()
        _ = harness.makeActiveModule(lidSettings)
        XCTAssertFalse(harness.hasMarker)
        XCTAssertNil(harness.context.notices.current)
    }

    func testSettingMadeByAnotherAppIsNeverUndoneAutomatically() {
        let harness = Harness()
        harness.sleepSetting.isSleepDisabled = true
        let module = harness.makeActiveModule(lidSettings)
        module.controller.toggleClosedLid()
        module.controller.toggle()
        module.deactivate()
        XCTAssertTrue(harness.sleepSetting.requests.isEmpty)
        XCTAssertFalse(harness.hasMarker)
    }

    func testQuitRequestsRestoreSynchronously() {
        let harness = Harness()
        let module = harness.makeActiveModule(lidSettings)
        module.controller.toggleClosedLid()
        harness.sleepSetting.outcome = nil
        module.deactivate()
        XCTAssertEqual(harness.sleepSetting.requests, [true, false])
        XCTAssertTrue(harness.hasMarker, "The marker must survive until sleep is confirmed restored")
    }

    func testEndingWhileEnablePromptIsOpenWithdrawsIt() {
        let harness = Harness()
        harness.sleepSetting.outcome = nil
        let controller = harness.makeActiveModule(lidSettings).controller
        controller.toggleClosedLid()
        XCTAssertTrue(controller.closedLid.isPending)
        controller.toggle()
        XCTAssertEqual(harness.sleepSetting.cancelCount, 1)
        XCTAssertFalse(controller.closedLid.isPending)
        XCTAssertFalse(harness.hasMarker)
    }

    func testQuickTogglesAskOnlyOnce() {
        let harness = Harness()
        let closedLid = harness.makeActiveModule(lidSettings).controller.closedLid
        harness.sleepSetting.isSlow = true
        harness.sleepSetting.outcome = nil
        closedLid.enable()
        closedLid.restore()
        closedLid.enable()
        harness.sleepSetting.finishReads()
        XCTAssertEqual(harness.sleepSetting.requests, [true])
    }

    func testUnreadableSettingIsNotClaimed() {
        let harness = Harness()
        harness.sleepSetting.isSleepDisabled = nil
        let controller = harness.makeActiveModule(lidSettings).controller
        controller.toggleClosedLid()
        XCTAssertTrue(harness.sleepSetting.requests.isEmpty)
        XCTAssertFalse(controller.closedLid.isPending)
        XCTAssertFalse(harness.hasMarker)
        XCTAssertEqual(harness.context.notices.current?.title, "Couldn’t change lid sleep")
    }

    func testSettingMadeByAnotherAppDuringTheDeclinedPromptIsNotClaimed() {
        let harness = Harness()
        harness.sleepSetting.outcome = nil
        let controller = harness.makeActiveModule(lidSettings).controller
        controller.toggleClosedLid()
        harness.sleepSetting.isSleepDisabled = true
        harness.sleepSetting.finish(.cancelled)
        XCTAssertFalse(controller.closedLid.isEngaged)
        XCTAssertFalse(harness.hasMarker)
        controller.toggle()
        XCTAssertEqual(harness.sleepSetting.requests, [true])
    }

    func testLowBatteryRefusesBeforeAskingForAPassword() {
        let harness = Harness()
        harness.power.status = PowerStatus(level: 15, isOnBattery: true)
        let controller = harness.makeActiveModule(lidSettings).controller
        controller.toggle()
        controller.toggleClosedLid()
        XCTAssertTrue(harness.sleepSetting.requests.isEmpty)
        XCTAssertNotNil(controller.session)
        XCTAssertEqual(harness.context.notices.current?.title, "Battery at 15%")
    }

    func testBatteryFloorAppliesEvenWhenBatteryOptionIsOff() {
        let harness = Harness()
        let controller = harness.makeActiveModule(lidSettings).controller
        controller.toggleClosedLid()
        harness.power.change(to: PowerStatus(level: 19, isOnBattery: true))
        XCTAssertNil(controller.session)
        XCTAssertEqual(harness.sleepSetting.requests, [true, false])
    }

    func testOptingOutRestores() {
        let harness = Harness()
        let module = harness.makeActiveModule(lidSettings)
        module.controller.toggleClosedLid()
        module.settings.allowsClosedLid = false
        XCTAssertFalse(module.controller.closedLid.isEngaged)
        XCTAssertNotNil(module.controller.session)
    }

    func testParsesPowerSettings() {
        XCTAssertEqual(SleepSettingRunner.parseSleepDisabled("System-wide:\n SleepDisabled\t\t1\nsleep 1"), true)
        XCTAssertEqual(SleepSettingRunner.parseSleepDisabled(" SleepDisabled\t\t0\n"), false)
        XCTAssertEqual(SleepSettingRunner.parseSleepDisabled("Currently in use:\n sleep 1"), false)
        XCTAssertNil(SleepSettingRunner.parseSleepDisabled(""))
    }

    func testInterpretsPromptResult() {
        XCTAssertEqual(SleepSettingRunner.outcome(status: 0, error: ""), .done)
        XCTAssertEqual(
            SleepSettingRunner.outcome(status: 1, error: "0:1: execution error: User canceled. (-128)\n"), .cancelled
        )
        XCTAssertEqual(SleepSettingRunner.outcome(status: 1, error: "No\n"), .failed("No"))
    }

    func testCommandIsFixed() {
        XCTAssertTrue(SleepSettingRunner.arguments(isDisabled: true)[3].hasPrefix(
            "do shell script \"/usr/bin/pmset -a disablesleep 1\" with prompt (item 1 of argv)"
        ))
        XCTAssertTrue(SleepSettingRunner.arguments(isDisabled: false)[3].hasPrefix(
            "do shell script \"/usr/bin/pmset -a disablesleep 0\" with prompt (item 1 of argv)"
        ))
    }
}
