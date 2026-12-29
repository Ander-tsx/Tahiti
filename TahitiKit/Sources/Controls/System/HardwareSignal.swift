import Foundation

/// Carries changes from a framework's own thread to the main one. The C callbacks that report them cannot capture
/// context, so they reach their listener by name.
struct HardwareSignal {
    static let audio = HardwareSignal(name: Notification.Name("TahitiControlsAudioDidChange"))
    static let brightness = HardwareSignal(name: Notification.Name("TahitiControlsBrightnessDidChange"))

    let name: Notification.Name

    /// Posting directly would block the calling thread until the main thread is free.
    func send() {
        DispatchQueue.main.async { NotificationCenter.default.post(name: name, object: nil) }
    }

    func observe(_ action: @escaping @MainActor () -> Void) -> any NSObjectProtocol {
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated(action)
        }
    }
}
