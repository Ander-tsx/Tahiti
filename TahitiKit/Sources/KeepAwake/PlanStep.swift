import Foundation

/// Step sizes for the duration and clock-time steppers.
enum PlanStep {
    static let presets: [TimeInterval] = [15, 30, 60, 120, 240].map { $0 * 60 }
    static let durationRange: ClosedRange<TimeInterval> = 5 * 60 ... 24 * 3600
    private static let quarterHour: TimeInterval = 15 * 60

    static func longer(than duration: TimeInterval) -> TimeInterval {
        min(duration + (duration < 3600 ? 300 : quarterHour), durationRange.upperBound)
    }

    static func shorter(than duration: TimeInterval) -> TimeInterval {
        max(duration - (duration <= 3600 ? 300 : quarterHour), durationRange.lowerBound)
    }

    /// The next quarter-hour mark that leaves at least 15 minutes.
    static func firstTime(after now: Date) -> Date {
        let earliest = now.timeIntervalSinceReferenceDate + quarterHour
        return Date(timeIntervalSinceReferenceDate: (earliest / quarterHour).rounded(.up) * quarterHour)
    }

    static func later(than date: Date, now: Date) -> Date {
        min(date.addingTimeInterval(quarterHour), firstTime(after: now).addingTimeInterval(23 * 3600))
    }

    static func earlier(than date: Date, now: Date) -> Date {
        max(date.addingTimeInterval(-quarterHour), firstTime(after: now))
    }
}
