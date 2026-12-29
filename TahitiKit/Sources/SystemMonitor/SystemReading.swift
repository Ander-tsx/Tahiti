import Foundation

/// The system's own judgement of how short memory is.
enum MemoryPressure: Int, Sendable {
    case normal = 1, warning = 2, critical = 4
}

/// How the Mac is doing at one moment.
struct SystemReading: Equatable, Sendable {
    struct Memory: Equatable, Sendable {
        var used: UInt64 = 0
        var total: UInt64 = 0
        var swap: UInt64 = 0
        var pressure = MemoryPressure.normal

        var fraction: Double { total > 0 ? Double(used) / Double(total) : 0 }
    }

    struct Storage: Equatable, Sendable {
        var free: Int64
        var total: Int64

        var usedFraction: Double { total > 0 ? 1 - Double(free) / Double(total) : 0 }
    }

    struct Battery: Equatable, Sendable {
        /// From 0 to 1.
        var level: Double
        var isCharging: Bool
        /// Watts leaving the battery, or entering it while it charges.
        var watts: Double?
        /// What a full charge holds now, next to when it was new.
        var health: Double?
    }

    /// From 0 to 1, counting every core. Unknown until there are two samples to compare.
    var processor: Double?
    var memory = Memory()
    var download: Double?
    var upload: Double?
    var storage: Storage?
    var battery: Battery?
    var heat = ProcessInfo.ThermalState.nominal
    var apps: [AppUsage] = []
}

/// An app together with all of its helper processes.
struct AppUsage: Identifiable, Equatable, Sendable {
    let name: String
    /// The app's bundle, or the tool itself.
    let path: String
    /// 1 is one whole core, as in Activity Monitor.
    var processor: Double
    var memory: UInt64

    var id: String { path }
}

/// Counters that only make sense next to an earlier sample.
struct SystemCounters: Sendable {
    var date: ContinuousClock.Instant
    var busyTicks: UInt64
    var totalTicks: UInt64
    var received: UInt64
    var sent: UInt64
    /// Nanoseconds of processor time by process.
    var processTimes: [pid_t: UInt64]
}
