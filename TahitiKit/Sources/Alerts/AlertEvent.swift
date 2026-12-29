import Foundation
import SwiftUI
import TahitiUI

enum AlertEvent: Equatable {
    case chargerConnected(PowerReading)
    case chargerDisconnected(level: Int)
    case lowBattery(level: Int, isCritical: Bool)
    case charged
    case outputChanged(SoundOutput)
    case networkLost
    case networkRestored(NetworkReading)
}

/// A shown alert, kept as text so the history reads the same later.
struct AlertRecord: Codable, Equatable, Identifiable {
    let id: UUID
    let date: Date
    let symbolName: String
    let title: String
    let detail: String?
    let isWarning: Bool
}

struct AlertsSettings: Codable, Equatable {
    var charger = true
    var charged = true
    var lowBattery = true
    var lowBatteryLevel = 20
    var criticalBatteryLevel = 10
    var output = true
    var network = true

    func allows(_ event: AlertEvent) -> Bool {
        switch event {
        case .chargerConnected, .chargerDisconnected: charger
        case .lowBattery: lowBattery
        case .charged: charged
        case .outputChanged: output
        case .networkLost, .networkRestored: network
        }
    }
}

extension AlertEvent {
    var symbolName: String {
        switch self {
        case .chargerConnected: "bolt.fill"
        case .chargerDisconnected: "powerplug"
        case let .lowBattery(_, isCritical): isCritical ? "battery.0percent" : "battery.25percent"
        case .charged: "battery.100percent"
        case let .outputChanged(output): output.symbolName
        case .networkLost: "wifi.slash"
        case let .networkRestored(reading): reading.symbolName
        }
    }

    var title: String {
        switch self {
        case .chargerConnected: String(localized: "Charger connected")
        case .chargerDisconnected: String(localized: "On battery power")
        case .lowBattery(_, isCritical: true): String(localized: "Battery almost empty")
        case .lowBattery: String(localized: "Low battery")
        case .charged: String(localized: "Battery charged")
        case let .outputChanged(output): output.name
        case .networkLost: String(localized: "No network connection")
        case .networkRestored: String(localized: "Back online")
        }
    }

    var detail: String? {
        switch self {
        case let .chargerConnected(reading): reading.battery.map { StatusFormat.percent($0.level) }
        case let .chargerDisconnected(level), let .lowBattery(level, _): StatusFormat.percent(level)
        case .charged, .networkLost: nil
        case .outputChanged: String(localized: "Sound output")
        case let .networkRestored(reading): reading.title
        }
    }

    var isWarning: Bool {
        switch self {
        case .lowBattery, .networkLost: true
        default: false
        }
    }

    var notice: Notice {
        Notice(
            symbolName: symbolName,
            title: title,
            detail: detail,
            tint: isWarning ? IslandPalette.warm : IslandPalette.accentTint,
            duration: isWarning ? 4 : 2.5,
            replacementKey: "alerts.\(topic)"
        )
    }

    func record(at date: Date) -> AlertRecord {
        AlertRecord(id: UUID(), date: date, symbolName: symbolName, title: title, detail: detail, isWarning: isWarning)
    }

    private var topic: String {
        switch self {
        case .chargerConnected, .chargerDisconnected, .lowBattery, .charged: "power"
        case .outputChanged: "output"
        case .networkLost, .networkRestored: "network"
        }
    }
}
