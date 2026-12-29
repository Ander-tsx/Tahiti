@testable import Alerts
import XCTest

final class PowerRulesTests: XCTestCase {
    private let settings = AlertsSettings()

    private func rules(startingAt reading: PowerReading) -> PowerRules {
        var rules = PowerRules()
        rules.rebase(to: reading, settings: settings)
        return rules
    }

    func testLowBatteryIsReportedOncePerLevel() {
        var rules = rules(startingAt: .battery(22))
        XCTAssertEqual(rules.events(for: .battery(21), settings: settings), [])
        XCTAssertEqual(
            rules.events(for: .battery(20), settings: settings), [.lowBattery(level: 20, isCritical: false)]
        )
        XCTAssertEqual(rules.events(for: .battery(19), settings: settings), [])
        XCTAssertEqual(rules.events(for: .battery(9), settings: settings), [.lowBattery(level: 9, isCritical: true)])
        XCTAssertEqual(rules.events(for: .battery(8), settings: settings), [])
    }

    func testStartingLowIsSilentUntilNextLevel() {
        var rules = rules(startingAt: .battery(18))
        XCTAssertEqual(rules.events(for: .battery(17), settings: settings), [])
        XCTAssertEqual(rules.events(for: .battery(10), settings: settings), [.lowBattery(level: 10, isCritical: true)])
    }

    func testChargingCycle() {
        var rules = rules(startingAt: .battery(50))
        XCTAssertEqual(rules.events(for: .charging(50), settings: settings), [.chargerConnected(.charging(50))])
        XCTAssertEqual(rules.events(for: .charging(100, isCharged: true), settings: settings), [.charged])
        XCTAssertEqual(rules.events(for: .charging(99), settings: settings), [])
        XCTAssertEqual(rules.events(for: .charging(100, isCharged: true), settings: settings), [])
        XCTAssertEqual(rules.events(for: .battery(99), settings: settings), [.chargerDisconnected(level: 99)])
    }

    func testConnectingWhenFullReportsOnlyTheCharger() {
        var rules = rules(startingAt: .battery(100))
        XCTAssertEqual(rules.events(for: .charging(100), settings: settings), [.chargerConnected(.charging(100))])
        XCTAssertEqual(rules.events(for: .charging(100, isCharged: true), settings: settings), [])
    }

    func testDisconnectingWhenLowReportsOnlyTheWarning() {
        var rules = rules(startingAt: .charging(15))
        XCTAssertEqual(
            rules.events(for: .battery(15), settings: settings), [.lowBattery(level: 15, isCritical: false)]
        )
    }

    func testDesktopHasNoEvents() {
        var rules = rules(startingAt: PowerReading())
        XCTAssertEqual(rules.events(for: PowerReading(), settings: settings), [])
    }

    func testParsesPowerSource() {
        let discharging: [String: Any] = [
            "Current Capacity": 72, "Max Capacity": 100, "Power Source State": "Battery Power", "Time to Empty": 340,
        ]
        XCTAssertEqual(PowerSource.reading(internalBattery: discharging, adapter: nil), .battery(72, minutes: 340))
        var estimating = discharging
        estimating["Time to Empty"] = -1
        XCTAssertNil(PowerSource.reading(internalBattery: estimating, adapter: nil).battery?.minutesRemaining)
        XCTAssertEqual(PowerSource.reading(internalBattery: nil, adapter: nil), PowerReading())
    }
}
