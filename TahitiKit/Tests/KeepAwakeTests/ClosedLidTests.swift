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

    func testNothingPrivilegedRunsUntilAsked() throws {
        let harness = try Harness()
        let controller = harness.makeActiveModule(lidSettings).controller
        controller.toggle()
        controller.toggle()
        XCTAssertTrue(harness.sleepSetting.requests.isEmpty)
    }

    func testEnableMarksAndSessionEndRestores() throws {
        let harness = try Harness()
        let controller = harness.makeActiveModule(lidSettings).controller
        controller.toggleClosedLid()
        XCTAssertNotNil(controller.session)
        XCTAssertTrue(controller.closedLid.isEngaged)
        XCTAssertTrue(harness.hasMarker)

        controller.toggle()
        XCTAssertEqual(harness.sleepSetting.requests, [true, false])
        XCTAssertFalse(harness.sleepSetting.isSleepDisabled)
        XCTAssertFalse(harness.hasMarker)
    }

    func testCancelledEnableLeavesNoMarker() throws {
        let harness = try Harness()
        harness.sleepSetting.outcome = .cancelled
        let controller = harness.makeActiveModule(lidSettings).controller
        controller.toggleClosedLid()
        XCTAssertFalse(controller.closedLid.isEngaged)
        XCTAssertFalse(controller.closedLid.isPending)
        XCTAssertFalse(harness.hasMarker)
        XCTAssertNotNil(controller.session)
    }

    func testCancelledRestoreKeepsWarningUntilApproved() throws {
        let harness = try Harness()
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

    func testNextLaunchAfterCrashWarnsWithoutPrompting() throws {
        let harness = try Harness()
        harness.setMarker()
        harness.sleepSetting.isSleepDisabled = true
        let module = harness.makeActiveModule(lidSettings)
        XCTAssertTrue(module.controller.needsSleepRestored)
        XCTAssertEqual(harness.context.notices.current?.title, "Sleep is still disabled")
        XCTAssertTrue(harness.sleepSetting.requests.isEmpty)
    }

    func testStaleMarkerIsClearedAtLaunch() throws {
        let harness = try Harness()
        harness.setMarker()
        _ = harness.makeActiveModule(lidSettings)
        XCTAssertFalse(harness.hasMarker)
        XCTAssertNil(harness.context.notices.current)
    }

    func testSettingMadeByAnotherAppIsNeverUndoneAutomatically() throws {
        let harness = try Harness()
        harness.sleepSetting.isSleepDisabled = true
        let module = harness.makeActiveModule(lidSettings)
        module.controller.toggleClosedLid()
        module.controller.toggle()
        module.deactivate()
        XCTAssertTrue(harness.sleepSetting.requests.isEmpty)
        XCTAssertFalse(harness.hasMarker)
    }

    func testQuitRequestsRestoreSynchronously() throws {
        let harness = try Harness()
        let module = harness.makeActiveModule(lidSettings)
        module.controller.toggleClosedLid()
        harness.sleepSetting.outcome = nil
        module.deactivate()
        XCTAssertEqual(harness.sleepSetting.requests, [true, false])
        XCTAssertTrue(harness.hasMarker, "The marker must survive until sleep is confirmed restored")
    }

    func testEndingWhileEnablePromptIsOpenWithdrawsIt() throws {
        let harness = try Harness()
        harness.sleepSetting.outcome = nil
        let controller = harness.makeActiveModule(lidSettings).controller
        controller.toggleClosedLid()
        XCTAssertTrue(controller.closedLid.isPending)
        controller.toggle()
        XCTAssertEqual(harness.sleepSetting.cancelCount, 1)
        XCTAssertFalse(controller.closedLid.isPending)
        XCTAssertFalse(harness.hasMarker)
    }

    func testBatteryFloorAppliesEvenWhenBatteryOptionIsOff() throws {
        let harness = try Harness()
        let controller = harness.makeActiveModule(lidSettings).controller
        controller.toggleClosedLid()
        harness.power.change(to: PowerStatus(level: 19, isOnBattery: true))
        XCTAssertNil(controller.session)
        XCTAssertEqual(harness.sleepSetting.requests, [true, false])
    }

    func testOptingOutRestores() throws {
        let harness = try Harness()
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
