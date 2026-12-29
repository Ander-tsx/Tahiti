import SwiftUI

/// Ticks twice per second of media, aligned with the displayed seconds, and only while the position moves.
struct PlaybackSchedule: TimelineSchedule {
    private static let mediaStep = 0.5

    let clock: PlaybackClock
    let duration: TimeInterval?

    func entries(from startDate: Date, mode _: TimelineScheduleMode) -> AnyIterator<Date> {
        var next: Date? = startDate
        return AnyIterator {
            guard let current = next else { return nil }
            next = tick(after: current)
            return current
        }
    }

    private func tick(after date: Date) -> Date? {
        guard clock.rate > 0 else { return nil }
        let position = clock.position(at: date, duration: nil)
        if let duration, position >= duration { return nil }
        // The margin keeps rounding from yielding the same step twice.
        let target = ((position + 0.01) / Self.mediaStep).rounded(.up) * Self.mediaStep
        return date.addingTimeInterval((target - position) / clock.rate)
    }
}
