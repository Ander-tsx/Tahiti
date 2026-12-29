/// Tells brightness key presses from the slow drift of automatic brightness, which must not cause notices.
struct BrightnessFilter {
    private static let window: Duration = .milliseconds(400)
    private static let noticeableStep = 0.03

    private var baseline: Double?
    private var windowStart: ContinuousClock.Instant?
    private var ignoredUntil: ContinuousClock.Instant?
    private var followedUntil: ContinuousClock.Instant?

    mutating func reset(to level: Double?) {
        self = BrightnessFilter()
        baseline = level
    }

    mutating func ignoreChanges(from now: ContinuousClock.Instant, level: Double) {
        reset(to: level)
        ignoredUntil = now + Self.window
    }

    mutating func isDeliberate(_ level: Double, at now: ContinuousClock.Instant) -> Bool {
        if let ignoredUntil, now < ignoredUntil {
            baseline = level
            return false
        }
        if let followedUntil, now < followedUntil {
            self.followedUntil = now + Self.window
            baseline = level
            windowStart = now
            return true
        }
        let isNewWindow = windowStart.map { now - $0 > Self.window } ?? true
        if isNewWindow { windowStart = now }
        guard let baseline, abs(level - baseline) >= Self.noticeableStep else {
            if isNewWindow { baseline = level }
            return false
        }
        self.baseline = level
        followedUntil = now + Self.window
        return true
    }
}
