/// Exponential back-off for a crashing helper. A long enough run clears the failures counted so far.
struct RestartPolicy: Sendable {
    var firstDelay = Duration.seconds(1)
    var longestDelay = Duration.seconds(30)
    var maximumFailures = 6
    var healthyRun = Duration.seconds(60)

    private var failures = 0

    init() {}

    /// Returns nil when it is time to give up.
    mutating func delay(afterRunningFor runtime: Duration) -> Duration? {
        failures = runtime >= healthyRun ? 1 : failures + 1
        guard failures < maximumFailures else { return nil }
        return min(longestDelay, firstDelay * (1 << (failures - 1)))
    }
}
