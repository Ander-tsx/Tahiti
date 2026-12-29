import Foundation

@MainActor
protocol AgendaAlarm: AnyObject {
    func schedule(at date: Date, action: @escaping @MainActor () -> Void)
    func cancel()
}

/// One-shot timer on the wall clock, which keeps counting while the Mac sleeps.
@MainActor
final class SystemAgendaAlarm: AgendaAlarm {
    private var timer: DispatchSourceTimer?

    func schedule(at date: Date, action: @escaping @MainActor () -> Void) {
        cancel()
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(wallDeadline: .now() + max(date.timeIntervalSinceNow, 0), leeway: .milliseconds(500))
        timer.setEventHandler { MainActor.assumeIsolated(action) }
        timer.resume()
        self.timer = timer
    }

    func cancel() {
        timer?.cancel()
        timer = nil
    }
}
