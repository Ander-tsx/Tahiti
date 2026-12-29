@testable import Controls
import SwiftUI
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
final class ControlsModuleTests: XCTestCase {
    func testExternalVolumeChangePostsReplaceableNotice() throws {
        let harness = try Harness()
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

    func testOwnChangesAreSilent() throws {
        let harness = try Harness()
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

    func testRaisingVolumeUnmutes() throws {
        let harness = try Harness()
        harness.audio.isMuted = true
        harness.module.activate()
        harness.model.setVolume(0.4)
        XCTAssertEqual(harness.audio.isMuted, false)
    }

    func testSwitchingDeviceIsSilentAndUpdatesLevel() throws {
        let harness = try Harness()
        harness.module.activate()
        harness.model.select(FakeAudio.airPods)
        XCTAssertEqual(harness.model.currentDevice, FakeAudio.airPods)
        XCTAssertEqual(harness.model.volume, 0.2)
        XCTAssertNil(harness.notice)
    }

    func testBrightnessKeysNotifyButSlowDriftDoesNot() throws {
        let harness = try Harness()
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

    func testNoticesCanBeTurnedOff() throws {
        let harness = try Harness()
        harness.module.settings = ControlsSettings(showsVolumeNotices: false, showsBrightnessNotices: false)
        harness.module.activate()
        harness.audio.setVolume(0.75)
        harness.display.setBrightness(0.1)
        XCTAssertNil(harness.notice)
    }

    func testDeactivateStopsObserving() throws {
        let harness = try Harness()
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
        let harness = try Harness()
        harness.module.activate()
        try snap(harness, "controls-full")
        harness.model.setMuted(true)
        harness.display.brightness = nil
        harness.display.setBrightness(0.05)
        try snap(harness, "controls-muted")

        let external = try Harness()
        external.audio.currentDeviceID = 3
        external.audio.volume = nil
        external.audio.isMuted = nil
        external.display.brightness = nil
        external.module.activate()
        try snap(external, "controls-no-volume")

        let empty = try Harness()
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
