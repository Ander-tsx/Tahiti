import Foundation

enum FocusPhase: String, Codable, Sendable {
    case focus, shortBreak, longBreak
}

/// Pomodoro state described only by dates, so it stays correct across sleep, clock changes and relaunches.
struct FocusTimer: Codable, Equatable, Sendable {
    enum Activity: Codable, Equatable, Sendable {
        case idle
        case running(since: Date, until: Date)
        case paused(remaining: TimeInterval)
    }

    struct Completion: Equatable {
        let phase: FocusPhase
        let wasAway: Bool
    }

    /// A phase noticed later than this ended while the Mac slept or the app was closed.
    static let awayThreshold: TimeInterval = 15

    private(set) var phase = FocusPhase.focus
    private(set) var completedSessions = 0
    private(set) var activity = Activity.idle
    private(set) var duration: TimeInterval

    init(settings: FocusSettings) {
        duration = Self.duration(of: .focus, settings: settings)
    }

    var endDate: Date? {
        if case let .running(_, until) = activity { until } else { nil }
    }

    var isIdle: Bool { activity == .idle }

    func remaining(at now: Date) -> TimeInterval {
        switch activity {
        case .idle: duration
        case let .running(_, until): min(max(until.timeIntervalSince(now), 0), duration)
        case let .paused(remaining): remaining
        }
    }

    /// Focus time of the current running stretch, never past its planned end.
    func focusedInterval(at now: Date) -> DateInterval? {
        guard phase == .focus, case let .running(since, until) = activity else { return nil }
        let end = min(now, until)
        return end > since ? DateInterval(start: since, end: end) : nil
    }

    mutating func start(at now: Date) {
        guard endDate == nil else { return }
        activity = .running(since: now, until: now.addingTimeInterval(remaining(at: now)))
    }

    mutating func pause(at now: Date) {
        guard endDate != nil else { return }
        activity = .paused(remaining: remaining(at: now))
    }

    mutating func extend(by interval: TimeInterval) {
        duration += interval
        switch activity {
        case .idle: break
        case let .running(since, until): activity = .running(since: since, until: until.addingTimeInterval(interval))
        case let .paused(remaining): activity = .paused(remaining: remaining + interval)
        }
    }

    /// Moves to the next phase without counting the current one as completed.
    mutating func skip(at now: Date, settings: FocusSettings) {
        let wasIdle = isIdle
        enter(phase == .focus ? .shortBreak : .focus, settings: settings)
        if !wasIdle, settings.startsAutomatically(phase) { start(at: now) }
    }

    mutating func resetPhase(settings: FocusSettings) {
        activity = .idle
        duration = Self.duration(of: phase, settings: settings)
    }

    mutating func finishIfDue(at now: Date, settings: FocusSettings) -> Completion? {
        guard let endDate, now >= endDate else { return nil }
        let completion = Completion(phase: phase, wasAway: now.timeIntervalSince(endDate) > Self.awayThreshold)
        if phase == .focus {
            completedSessions += 1
            let isCycleDone = completedSessions >= settings.sessionsBeforeLongBreak
            enter(isCycleDone ? .longBreak : .shortBreak, settings: settings)
        } else {
            enter(.focus, settings: settings)
        }
        if !completion.wasAway, settings.startsAutomatically(phase) { start(at: now) }
        return completion
    }

    private mutating func enter(_ next: FocusPhase, settings: FocusSettings) {
        if phase == .longBreak { completedSessions = 0 }
        phase = next
        resetPhase(settings: settings)
    }

    private static func duration(of phase: FocusPhase, settings: FocusSettings) -> TimeInterval {
        TimeInterval(settings.minutes(for: phase) * 60)
    }
}
