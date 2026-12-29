import Foundation
import TahitiUI

extension AwakeEvent {
    /// Important events are shown even when session notices are turned off.
    var isImportant: Bool {
        switch self {
        case .started, .ended(.stopped), .ended(.timeUp), .ended(.appsQuit), .ended(.adapterDisconnected),
             .closedLid(.enabled), .closedLid(.restored), .closedLid(.enableCancelled):
            false
        case .ended(.lowBattery), .refusedLowBattery, .failed,
             .closedLid(.stillDisabled), .closedLid(.alreadyDisabled), .closedLid(.failed):
            true
        }
    }

    var notice: Notice {
        switch self {
        case let .started(plan): .keepAwake("cup.and.saucer.fill", String(localized: "Keep Awake on"), plan.summary)
        case let .ended(reason): .keepAwake(reason)
        case let .refusedLowBattery(level, threshold): .warning(
                "battery.25percent",
                String(localized: "Battery at \(level)%"),
                String(localized: "Keep Awake is off below \(threshold)%")
            )
        case .failed: .warning(
                "exclamationmark.triangle.fill",
                String(localized: "Couldn’t keep your Mac awake"),
                String(localized: "macOS refused the request. Try again.")
            )
        case let .closedLid(event): .closedLid(event)
        }
    }
}

extension AwakeSession.Plan {
    var summary: String {
        switch self {
        case .indefinite: String(localized: "Until you turn it off")
        case let .duration(duration): String(localized: "For \(AwakeFormat.duration(duration))")
        case let .until(date): String(localized: "Until \(AwakeFormat.time(date))")
        case let .whileRunning(apps): String(localized: "While \(AwakeFormat.names(apps)) runs")
        }
    }
}

private extension Notice {
    static let awakeKey = "keep-awake"

    static func keepAwake(_ symbol: String, _ title: String, _ detail: String? = nil) -> Notice {
        Notice(
            symbolName: symbol,
            title: title,
            detail: detail,
            tint: IslandPalette.accentTint,
            replacementKey: awakeKey
        )
    }

    static func warning(_ symbol: String, _ title: String, _ detail: String) -> Notice {
        Notice(
            symbolName: symbol, title: title, detail: detail, tint: IslandPalette.warm, duration: 5,
            replacementKey: awakeKey
        )
    }

    static func keepAwake(_ reason: AwakeSession.EndReason) -> Notice {
        let title = String(localized: "Keep Awake off")
        let symbol = "moon.zzz.fill"
        return switch reason {
        case .stopped: keepAwake(symbol, title)
        case .timeUp: keepAwake(symbol, title, String(localized: "Time is up"))
        case .appsQuit: keepAwake(symbol, title, String(localized: "The chosen apps quit"))
        case .adapterDisconnected: keepAwake(symbol, title, String(localized: "Power adapter disconnected"))
        case let .lowBattery(level): warning("battery.25percent", title, String(localized: "Battery at \(level)%"))
        }
    }

    static func closedLid(_ event: ClosedLidController.Event) -> Notice {
        let symbol = "laptopcomputer"
        return switch event {
        case .enabled:
            keepAwake(symbol, String(localized: "Awake with the lid closed"), String(localized: "Keep it ventilated"))
        case .restored:
            keepAwake(symbol, String(localized: "Lid sleep restored"))
        case .enableCancelled:
            keepAwake(symbol, String(localized: "Lid setting unchanged"), String(localized: "Closing the lid sleeps"))
        case .stillDisabled: warning(
                symbol,
                String(localized: "Sleep is still disabled"),
                String(localized: "Open Keep Awake to restore it")
            )
        case .alreadyDisabled: warning(
                symbol,
                String(localized: "Sleep is already disabled"),
                String(localized: "Another app or command did it")
            )
        case let .failed(message): warning(
                symbol,
                String(localized: "Couldn’t change lid sleep"),
                message.isEmpty ? String(localized: "macOS didn’t apply the setting") : message
            )
        }
    }
}
