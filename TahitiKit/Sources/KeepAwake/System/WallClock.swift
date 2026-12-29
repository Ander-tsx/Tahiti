import AppKit

final class WallClock: SessionClock {
    private var timer: (any DispatchSourceTimer)?
    private var wakeObserver: (any NSObjectProtocol)?
    private var clockObserver: (any NSObjectProtocol)?

    var now: Date { Date() }

    var uptime: TimeInterval {
        TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / TimeInterval(NSEC_PER_SEC)
    }

    func start(onChange: @escaping @MainActor () -> Void) {
        stop()
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in MainActor.assumeIsolated(onChange) }
        clockObserver = NotificationCenter.default.addObserver(
            forName: .NSSystemClockDidChange, object: nil, queue: .main
        ) { _ in MainActor.assumeIsolated(onChange) }
    }

    /// A wall-clock deadline, unlike `Timer`, keeps counting while the Mac sleeps.
    func schedule(at date: Date, action: @escaping @MainActor () -> Void) {
        cancel()
        let interval = date.timeIntervalSince1970
        let seconds = interval.rounded(.down)
        let deadline = timespec(tv_sec: Int(seconds), tv_nsec: Int((interval - seconds) * Double(NSEC_PER_SEC)))
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(wallDeadline: DispatchWallTime(timespec: deadline), leeway: .milliseconds(50))
        timer.setEventHandler { MainActor.assumeIsolated(action) }
        timer.resume()
        self.timer = timer
    }

    func cancel() {
        timer?.cancel()
        timer = nil
    }

    func stop() {
        cancel()
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        if let clockObserver { NotificationCenter.default.removeObserver(clockObserver) }
        wakeObserver = nil
        clockObserver = nil
    }
}
