import Foundation

struct AwakeSession: Equatable {
    enum Plan: Equatable {
        case indefinite
        case duration(TimeInterval)
        case until(Date)
        case whileRunning([RunningApp])
    }

    enum Origin {
        case user, launch, powerAdapter
    }

    enum EndReason: Equatable {
        case stopped, timeUp, appsQuit, adapterDisconnected
        case lowBattery(level: Int)
    }

    let plan: Plan
    let origin: Origin
    let startDate: Date
    private(set) var endDate: Date?
    private let uptimeDeadline: TimeInterval?

    init(plan: Plan, origin: Origin, now: Date, uptime: TimeInterval) {
        self.plan = plan
        self.origin = origin
        startDate = now
        switch plan {
        case .indefinite, .whileRunning:
            endDate = nil
            uptimeDeadline = nil
        case let .duration(duration):
            endDate = now.addingTimeInterval(duration)
            uptimeDeadline = uptime + duration
        case let .until(date):
            endDate = date
            uptimeDeadline = nil
        }
    }

    /// A duration measures elapsed time, so its end moves when the clock is set. A chosen clock time does not.
    mutating func realign(now: Date, uptime: TimeInterval) {
        guard let uptimeDeadline else { return }
        endDate = now.addingTimeInterval(uptimeDeadline - uptime)
    }

    func remainingFraction(at date: Date) -> Double {
        guard let endDate else { return 1 }
        let total: TimeInterval = if case let .duration(duration) = plan {
            duration
        } else {
            endDate.timeIntervalSince(startDate)
        }
        guard total > 0 else { return 0 }
        return min(max(endDate.timeIntervalSince(date) / total, 0), 1)
    }
}
