import AppKit

/// One-shot alarm on the wall clock. Also fires on wake, so actions must tolerate being called early.
@MainActor
public protocol WallClockAlarm: AnyObject {
    func schedule(at date: Date, action: @escaping @MainActor () -> Void)
    func cancel()
}

@MainActor
public final class SystemWallClockAlarm: WallClockAlarm {
    private var timer: DispatchSourceTimer?
    private var wakeObserver: NSObjectProtocol?

    public init() {}

    public func schedule(at date: Date, action: @escaping @MainActor () -> Void) {
        cancel()
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(wallDeadline: .now() + max(date.timeIntervalSinceNow, 0), leeway: .milliseconds(50))
        timer.setEventHandler { MainActor.assumeIsolated(action) }
        timer.resume()
        self.timer = timer
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in MainActor.assumeIsolated(action) }
    }

    public func cancel() {
        timer?.cancel()
        timer = nil
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        wakeObserver = nil
    }
}
