import AppKit

/// Fires once at a wall-clock date, and again on wake so an overdue date is noticed at once.
@MainActor
protocol FocusAlarm: AnyObject {
    func schedule(at date: Date, action: @escaping @MainActor () -> Void)
    func cancel()
}

@MainActor
final class SystemFocusAlarm: FocusAlarm {
    private var timer: DispatchSourceTimer?
    private var wakeObserver: NSObjectProtocol?

    func schedule(at date: Date, action: @escaping @MainActor () -> Void) {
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

    func cancel() {
        timer?.cancel()
        timer = nil
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        wakeObserver = nil
    }
}
