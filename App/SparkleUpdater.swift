import AppKit
import Observation
import Sparkle
import TahitiShell

/// Sparkle asks for permission before the first automatic check, and shows the windows of an update. Versions it finds
/// in the background are announced by the island instead.
@MainActor
@Observable
final class SparkleUpdater: NSObject, AppUpdater {
    private(set) var availableVersion: String?
    private var settings = (checks: false, installs: false)
    @ObservationIgnored private var observers: [NSKeyValueObservation] = []
    @ObservationIgnored private lazy var controller = SPUStandardUpdaterController(
        startingUpdater: false, updaterDelegate: nil, userDriverDelegate: self
    )

    var checksAutomatically: Bool {
        get { settings.checks }
        set { controller.updater.automaticallyChecksForUpdates = newValue }
    }

    var installsAutomatically: Bool {
        get { settings.installs }
        set { controller.updater.automaticallyDownloadsUpdates = newValue }
    }

    func start() {
        controller.startUpdater()
        let updater = controller.updater
        observers = [
            updater.observe(\.automaticallyChecksForUpdates, options: .initial) { [weak self] updater, _ in
                MainActor.assumeIsolated { self?.settings.checks = updater.automaticallyChecksForUpdates }
            },
            updater.observe(\.automaticallyDownloadsUpdates, options: .initial) { [weak self] updater, _ in
                MainActor.assumeIsolated { self?.settings.installs = updater.automaticallyDownloadsUpdates }
            },
        ]
    }

    func check() {
        NSApp.activate()
        controller.checkForUpdates(nil)
    }
}

extension SparkleUpdater: @preconcurrency SPUStandardUserDriverDelegate {
    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(
        _: SUAppcastItem, andInImmediateFocus _: Bool
    ) -> Bool {
        false
    }

    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state _: SPUUserUpdateState
    ) {
        if !handleShowingUpdate { availableVersion = update.displayVersionString }
    }

    func standardUserDriverWillFinishUpdateSession() {
        availableVersion = nil
    }
}
