@testable import Alerts
import SwiftUI
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
final class AlertsModuleTests: XCTestCase {
    func testNothingIsReportedAtLaunch() async throws {
        let harness = Harness(power: .battery(5))
        try await harness.waitUntilSettled()
        XCTAssertNil(harness.context.notices.current)
        XCTAssertTrue(harness.module.history.isEmpty)
    }

    func testChargerNoticeAndHistoryPersist() async throws {
        let harness = Harness()
        harness.power.send(.charging(72))
        XCTAssertEqual(harness.module.status.power?.isOnBattery, false)
        XCTAssertNil(harness.context.notices.current)
        try await harness.waitUntilSettled()
        XCTAssertEqual(harness.context.notices.current?.title, "Charger connected")
        let saved = harness.context.preferences.load([AlertRecord].self, for: AlertsModule.historyKey)
        XCTAssertEqual(saved?.map(\.title), ["Charger connected"])

        harness.module.clearHistory()
        XCTAssertTrue(harness.module.history.isEmpty)
    }

    func testMomentaryChangesAreIgnored() async throws {
        let harness = Harness()
        harness.power.send(.charging(72))
        harness.power.send(.battery(72))
        harness.output.send(.airPods)
        harness.output.send(.speakers)
        harness.network.send(.offline)
        harness.network.send(.wifi)
        try await harness.waitUntilSettled()
        XCTAssertEqual(harness.titles, [])
    }

    func testOutputAndNetworkEvents() async throws {
        let harness = Harness()
        harness.output.send(.airPods)
        harness.network.send(.offline)
        try await harness.waitUntilSettled()
        XCTAssertEqual(Set(harness.titles), ["AirPods Pro", "No network connection"])
        harness.network.send(.ethernet)
        try await harness.waitUntilSettled()
        XCTAssertEqual(harness.titles.first, "Back online")
        harness.network.send(.wifi)
        try await harness.waitUntilSettled()
        XCTAssertEqual(harness.titles.count, 3)
    }

    func testJoiningWiFiAfterLoginIsSilent() async throws {
        let harness = Harness(network: nil)
        harness.network.send(.offline)
        try await harness.waitUntilSettled()
        harness.network.send(.wifi)
        try await harness.waitUntilSettled()
        XCTAssertEqual(harness.titles, [])
        harness.network.send(.offline)
        try await harness.waitUntilSettled()
        XCTAssertEqual(harness.titles, ["No network connection"])
    }

    func testOutputChosenInTheOpenIslandIsOnlyRecorded() async throws {
        let harness = Harness()
        harness.context.island.expand()
        harness.output.send(.airPods)
        try await harness.waitUntilSettled()
        XCTAssertEqual(harness.titles, ["AirPods Pro"])
        XCTAssertNil(harness.context.notices.current)
    }

    func testDisabledAlertsAreNeitherShownNorRecorded() async throws {
        let harness = Harness()
        harness.module.settings.charger = false
        harness.module.settings.output = false
        harness.module.settings.network = false
        harness.power.send(.charging(72))
        harness.output.send(.airPods)
        harness.network.send(.offline)
        try await harness.waitUntilSettled()
        XCTAssertEqual(harness.titles, [])
        XCTAssertNil(harness.context.notices.current)
    }

    func testDeactivateCancelsPendingAlerts() async throws {
        let harness = Harness()
        harness.output.send(.airPods)
        harness.module.deactivate()
        XCTAssertFalse(harness.output.isRunning)
        try await harness.waitUntilSettled()
        XCTAssertEqual(harness.titles, [])
    }

    func testLiveSourcesReportStatus() async {
        let sources = StatusSources.live()
        let reading = expectation(description: "network")
        sources.network.start { reading.fulfill() }
        sources.power.start {}
        sources.output.start {}
        await fulfillment(of: [reading], timeout: 5)
        XCTAssertNotNil(sources.network.current)
        XCTAssertNotNil(sources.power.current)
        sources.network.stop()
        sources.power.stop()
        sources.output.stop()
    }

    func testSnapshots() async throws {
        let harness = Harness()
        try snap(harness, "alerts-empty")
        harness.power.send(.charging(72))
        harness.output.send(.airPods)
        try await harness.waitUntilSettled()
        harness.network.send(.offline)
        try await harness.waitUntilSettled()
        harness.power.send(.battery(18, minutes: 42))
        try await harness.waitUntilSettled()
        try snap(harness, "alerts-populated")
        try snapshotFitted(harness.module, name: "alerts")
        try snapshotWidgets(harness.module, name: "alerts")
        try snap(Harness(power: PowerReading()), "alerts-desktop")
        try snapshot(
            harness.module.makeSettingsView(), size: CGSize(width: 480, height: 420), name: "alerts-settings",
            background: Color(nsColor: .windowBackgroundColor)
        )
    }

    private func snap(_ harness: Harness, _ name: String) throws {
        try snapshot(harness.module.makeContentView(), size: IslandMetrics.contentSize, name: name)
    }
}
