import AppKit

/// AppKit has no pasteboard notification, so this compares a counter on a coalesced timer.
@MainActor
final class ClipboardMonitor {
    /// Receives the bundle identifier of the app that was frontmost when the copy happened.
    var onChange: ((String?) -> Void)?

    private let client: PasteboardClient
    private let frontmostApp: () -> String?
    private var lastChangeCount = 0
    private var currentApp: String?
    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []

    init(client: PasteboardClient, frontmostApp: @escaping () -> String?) {
        self.client = client
        self.frontmostApp = frontmostApp
    }

    /// Existing contents are treated as already seen.
    func start() {
        guard observers.isEmpty else { return }
        markSeen()
        currentApp = frontmostApp()
        observe(NSWorkspace.didActivateApplicationNotification) { $0.appDidChange() }
        observe(NSWorkspace.screensDidSleepNotification) { $0.stopTimer() }
        observe(NSWorkspace.screensDidWakeNotification) { $0.startTimer() }
        startTimer()
    }

    func stop() {
        stopTimer()
        observers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        observers = []
    }

    func markSeen() {
        lastChangeCount = client.changeCount
    }

    func check() {
        guard client.changeCount != lastChangeCount else { return }
        markSeen()
        onChange?(currentApp)
    }

    /// Checking before updating the app attributes a last-moment copy to the app being left.
    func appDidChange() {
        check()
        currentApp = frontmostApp()
    }

    private func startTimer() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 0.6, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer.tolerance = 0.3
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func observe(_ name: Notification.Name, handler: @escaping @MainActor (ClipboardMonitor) -> Void) {
        let center = NSWorkspace.shared.notificationCenter
        observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                if let self { handler(self) }
            }
        })
    }
}
