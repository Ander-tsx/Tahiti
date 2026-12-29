import Observation

/// Finds and installs new versions of the app, which decides how.
@MainActor
public protocol AppUpdater: AnyObject, Observable {
    /// A version found in the background that the user has not seen yet.
    var availableVersion: String? { get }
    var checksAutomatically: Bool { get set }
    var installsAutomatically: Bool { get set }

    func start()
    /// Looks for a new version, or shows the one already found.
    func check()
}
