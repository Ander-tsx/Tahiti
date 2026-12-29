import AppKit

final class WorkspaceApps: AppMonitoring {
    private var launchObserver: (any NSObjectProtocol)?
    private var appsObservation: NSKeyValueObservation?

    var runningApps: [RunningApp] {
        let ownID = Bundle.main.bundleIdentifier
        var seen: Set<String> = []
        return NSWorkspace.shared.runningApplications
            .compactMap { app in
                guard
                    app.activationPolicy == .regular, !app.isTerminated,
                    let id = app.bundleIdentifier, id != ownID, seen.insert(id).inserted
                else { return nil }
                return RunningApp(id: id, name: app.localizedName ?? id)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func isRunning(_ id: String) -> Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: id).contains { !$0.isTerminated }
    }

    /// macOS posts no notification when an app without a Dock icon quits, so the list itself is observed too.
    func start(onChange: @escaping @MainActor () -> Void) {
        stop()
        launchObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { _ in MainActor.assumeIsolated(onChange) }
        appsObservation = NSWorkspace.shared.observe(\.runningApplications) { _, _ in
            MainActor.assumeIsolated(onChange)
        }
    }

    func stop() {
        if let launchObserver { NSWorkspace.shared.notificationCenter.removeObserver(launchObserver) }
        launchObserver = nil
        appsObservation = nil
    }
}
