import Foundation

struct PowerStatus: Equatable {
    /// Nil on Macs without a battery.
    var level: Int?
    var isOnBattery = false

    func batteryLevel(below threshold: Int) -> Int? {
        guard isOnBattery, let level, level < threshold else { return nil }
        return level
    }
}

struct RunningApp: Identifiable, Hashable {
    /// Bundle identifier.
    let id: String
    let name: String
}

@MainActor
protocol AssertionHolding: AnyObject {
    /// Replaces what is currently held. Returns false when macOS rejects the request.
    func hold(keepsDisplayOn: Bool) -> Bool
    func release()
}

@MainActor
protocol PowerMonitoring: AnyObject {
    var status: PowerStatus { get }
    func start(onChange: @escaping @MainActor () -> Void)
    func stop()
}

@MainActor
protocol AppMonitoring: AnyObject {
    /// Apps worth choosing, which are the ones in the Dock.
    var runningApps: [RunningApp] { get }
    /// Also true for an app that has hidden its Dock icon since it was chosen.
    func isRunning(_ id: String) -> Bool
    func start(onChange: @escaping @MainActor () -> Void)
    func stop()
}

@MainActor
protocol SessionClock: AnyObject {
    var now: Date { get }
    /// Seconds since boot, including time asleep and unaffected by clock changes.
    var uptime: TimeInterval { get }
    /// `onChange` runs after the Mac wakes or its clock is set.
    func start(onChange: @escaping @MainActor () -> Void)
    func schedule(at date: Date, action: @escaping @MainActor () -> Void)
    func cancel()
    func stop()
}

@MainActor
struct AwakeSystem {
    let assertions: any AssertionHolding
    let power: any PowerMonitoring
    let apps: any AppMonitoring
    let clock: any SessionClock

    static func live() -> AwakeSystem {
        AwakeSystem(
            assertions: PowerAssertions(), power: BatteryMonitor(), apps: WorkspaceApps(), clock: WallClock()
        )
    }
}
