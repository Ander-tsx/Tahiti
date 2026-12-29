import SwiftUI
import TahitiUI

extension FocusPhase {
    var title: String {
        switch self {
        case .focus: String(localized: "Focus")
        case .shortBreak: String(localized: "Short Break")
        case .longBreak: String(localized: "Long Break")
        }
    }

    var finishedTitle: String {
        self == .focus ? String(localized: "Focus finished") : String(localized: "Break finished")
    }

    var symbolName: String { self == .focus ? "timer" : "cup.and.saucer.fill" }

    var tint: Color { self == .focus ? IslandPalette.accentTint : IslandPalette.warm }

    func upNextText(minutes: Int, isRunning: Bool) -> String {
        let length = Duration.seconds(minutes * 60).formatted(.units(allowed: [.minutes], width: .abbreviated))
        return isRunning
            ? String(localized: "\(title) started, \(length)")
            : String(localized: "Up next: \(title), \(length)")
    }
}

extension FocusTimer.Activity {
    /// What the main button does.
    var actionTitle: LocalizedStringKey {
        switch self {
        case .idle: "Start"
        case .running: "Pause"
        case .paused: "Resume"
        }
    }
}

enum FocusFormat {
    /// Rounds up so a new phase shows its full length and zero appears only at the end.
    static func countdown(_ remaining: TimeInterval) -> String {
        let seconds = Duration.seconds(Int((remaining - 0.05).rounded(.up)))
        return remaining >= 3600
            ? seconds.formatted(.time(pattern: .hourMinuteSecond))
            : seconds.formatted(.time(pattern: .minuteSecond(padMinuteToLength: 2)))
    }

    static func total(_ interval: TimeInterval) -> String {
        Duration.seconds(Int(interval / 60) * 60)
            .formatted(.units(allowed: [.hours, .minutes], width: .abbreviated, zeroValueUnits: .hide))
    }
}
