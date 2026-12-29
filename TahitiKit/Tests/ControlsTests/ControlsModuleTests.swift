@testable import Controls
import SwiftUI
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
final class ControlsModuleTests: XCTestCase {
    func testExternalVolumeChangePostsReplaceableNotice() {
        let harness = Harness()
        harness.module.activate()
        XCTAssertNil(harness.notice)
        harness.audio.setVolume(0.75)
        XCTAssertEqual(harness.notice?.level, 0.75)
        harness.audio.setVolume(0.25)
        XCTAssertEqual(harness.notice?.level, 0.25)
        harness.audio.setMuted(true)
        XCTAssertEqual(harness.notice?.title, "Muted")
        harness.context.notices.dismiss()
        XCTAssertNil(harness.notice)
    }

    func testOwnChangesAreSilent() {
        let harness = Harness()
        harness.module.activate()
        harness.model.setVolume(0.333)
        harness.model.setMuted(true)
        harness.model.setBrightness(0.1)
        XCTAssertNil(harness.notice)
        XCTAssertEqual(harness.audio.isMuted, true)
        XCTAssertEqual(harness.display.brightness, 0.1)

        harness.now += .seconds(1)
        harness.audio.setVolume(0.9)
        XCTAssertNotNil(harness.notice)
    }

    func testRaisingVolumeUnmutes() {
        let harness = Harness()
        harness.audio.isMuted = true
        harness.module.activate()
        harness.model.setVolume(0.4)
        XCTAssertEqual(harness.audio.isMuted, false)
    }

    func testSwitchingDeviceIsSilentAndUpdatesLevel() {
        let harness = Harness()
        harness.module.activate()
        harness.model.select(FakeAudio.airPods)
        XCTAssertEqual(harness.model.currentDevice, FakeAudio.airPods)
        XCTAssertEqual(harness.model.volume, 0.2)
        XCTAssertNil(harness.notice)
    }

    func testNewDeviceMayRestoreItsVolumeSilently() {
        let harness = Harness()
        harness.module.activate()
        harness.audio.select(2)
        harness.now += .milliseconds(600)
        harness.audio.setVolume(0.6)
        XCTAssertNil(harness.notice)
        harness.now += .seconds(1)
        harness.audio.setVolume(0.7)
        XCTAssertNotNil(harness.notice)
    }

    func testVisibleSlidersNeedNoNotice() {
        let harness = Harness()
        harness.module.activate()
        let tab = UUID(), widget = UUID()
        harness.module.setVisible(tab, true)
        harness.module.setVisible(widget, true)
        harness.module.setVisible(tab, false)
        harness.context.island.expand()
        harness.audio.setVolume(0.75)
        XCTAssertNil(harness.notice)
        harness.module.setVisible(widget, false)
        harness.context.island.collapse()
        harness.audio.setVolume(0.25)
        XCTAssertNotNil(harness.notice)
    }

    func testHardwareCallbacksDoNotWaitForTheMainThread() {
        let posted = expectation(description: "posted")
        let received = expectation(description: "received")
        let observer = HardwareSignal.brightness.observe { received.fulfill() }
        defer { NotificationCenter.default.removeObserver(observer) }
        let semaphore = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            HardwareSignal.brightness.send()
            semaphore.signal()
            posted.fulfill()
        }
        XCTAssertEqual(semaphore.wait(timeout: .now() + 1), .success)
        wait(for: [posted, received], timeout: 2)
    }

    func testBrightnessKeysNotifyButSlowDriftDoesNot() {
        let harness = Harness()
        harness.module.activate()
        for step in 1 ... 20 {
            harness.now += .milliseconds(250)
            harness.display.setBrightness(0.7 - Double(step) * 0.008)
        }
        XCTAssertNil(harness.notice)
        harness.now += .seconds(1)
        harness.display.setBrightness(0.6)
        harness.now += .milliseconds(20)
        harness.display.setBrightness(0.61)
        XCTAssertEqual(harness.notice?.level, 0.61)
    }

    func testNoticesCanBeTurnedOff() {
        let harness = Harness()
        harness.module.settings = ControlsSettings(showsVolumeNotices: false, showsBrightnessNotices: false)
        harness.module.activate()
        harness.audio.setVolume(0.75)
        harness.display.setBrightness(0.1)
        XCTAssertNil(harness.notice)
    }

    func testDeactivateStopsObserving() {
        let harness = Harness()
        harness.module.activate()
        harness.module.deactivate()
        XCTAssertFalse(harness.audio.isRunning)
    }

    func testMissingFrameworkDisablesBrightness() {
        XCTAssertNil(DisplayServices(path: "/nonexistent"))
        let display = BuiltInDisplay(services: nil)
        display.start {}
        XCTAssertNil(display.brightness)
    }

    func testScrollDirection() {
        let natural = ScrollReaderView.levelChange(deltaX: 0, deltaY: -10, isPrecise: true, isNatural: true)
        let classic = ScrollReaderView.levelChange(deltaX: 0, deltaY: 10, isPrecise: true, isNatural: false)
        XCTAssertGreaterThan(natural, 0)
        XCTAssertGreaterThan(classic, 0)
        XCTAssertGreaterThan(
            ScrollReaderView.levelChange(deltaX: 10, deltaY: 1, isPrecise: true, isNatural: true), 0
        )
    }

    func testReadsLiveOutput() {
        let output = CoreAudioOutput()
        output.start {}
        defer { output.stop() }
        if let id = output.currentDeviceID {
            XCTAssertTrue(output.devices.contains { $0.id == id })
        }
        if let volume = output.volume { XCTAssertTrue((0 ... 1).contains(volume)) }
    }

    func testSnapshots() throws {
        let harness = Harness()
        harness.module.activate()
        try snap(harness, "controls-full")
        try snapshotFitted(harness.module, name: "controls")
        try snapshotWidgets(harness.module, name: "controls")
        harness.model.setMuted(true)
        harness.display.brightness = nil
        harness.display.setBrightness(0.05)
        try snap(harness, "controls-muted")

        let external = Harness()
        external.audio.currentDeviceID = 3
        external.audio.volume = nil
        external.audio.isMuted = nil
        external.display.brightness = nil
        external.module.activate()
        try snap(external, "controls-no-volume")
        try snapshotFitted(external.module, name: "controls-external")
        try snapshotWidgets(external.module, name: "controls-external")

        let empty = Harness()
        empty.audio.devices = []
        empty.display.brightness = nil
        empty.module.activate()
        try snap(empty, "controls-empty")
        try snapshot(
            harness.module.makeSettingsView(), size: CGSize(width: 480, height: 200), name: "controls-settings",
            background: Color(nsColor: .windowBackgroundColor)
        )
    }

    private func snap(_ harness: Harness, _ name: String) throws {
        try snapshot(harness.module.makeContentView(), size: IslandMetrics.contentSize, name: name)
    }
}
