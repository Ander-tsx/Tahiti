import Foundation
import SwiftUI

enum AwakeFormat {
    static func duration(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }

    /// Rounds up, so a session never reads as zero minutes, and counts seconds during the last minute.
    static func remaining(until end: Date, from now: Date) -> String {
        let seconds = max(end.timeIntervalSince(now), 0).rounded()
        if seconds < 60 { return Duration.seconds(seconds).formatted(.units(allowed: [.seconds], width: .narrow)) }
        return duration((seconds / 60).rounded(.up) * 60)
    }

    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    static func names(_ apps: [RunningApp]) -> String {
        apps.map(\.name).formatted(.list(type: .or))
    }
}

/// Updates only when the remaining time reads differently: each minute, then each second at the end.
struct CountdownSchedule: TimelineSchedule {
    let end: Date

    func entries(from start: Date, mode _: Mode) -> UnfoldFirstSequence<Date> {
        sequence(first: start) { date in
            let remaining = end.timeIntervalSince(date).rounded()
            guard remaining > 0 else { return nil }
            let next = remaining > 60 ? ((remaining / 60).rounded(.up) - 1) * 60 : remaining - 1
            return end.addingTimeInterval(-next)
        }
    }
}
