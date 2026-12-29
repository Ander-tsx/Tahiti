import AppKit

final class WorkspaceApps: AppMonitoring {
    private var observers: [any NSObjectProtocol] = []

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

    func start(onChange: @escaping @MainActor () -> Void) {
        stop()
        let names = [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification]
        observers = names.map { name in
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated(onChange)
            }
        }
    }

    func stop() {
        observers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        observers = []
    }
}
