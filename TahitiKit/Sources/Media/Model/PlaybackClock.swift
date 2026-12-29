import Foundation

/// Playback position as a point in time plus a rate, so it can be read at any moment without polling.
struct PlaybackClock: Equatable, Sendable {
    var elapsed: TimeInterval = 0
    var anchor: Date
    /// Zero while paused.
    var rate: Double = 0

    func position(at date: Date, duration: TimeInterval?) -> TimeInterval {
        let position = max(0, elapsed + max(0, date.timeIntervalSince(anchor)) * rate)
        return duration.map { min($0, position) } ?? position
    }

    /// Same position at `date`, continuing at a different rate.
    func rebased(at date: Date, rate: Double) -> PlaybackClock {
        PlaybackClock(elapsed: position(at: date, duration: nil), anchor: date, rate: rate)
    }
}
