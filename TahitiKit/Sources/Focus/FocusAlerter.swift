import AppKit
import UserNotifications

@MainActor
protocol FocusAlerter: AnyObject {
    func play(_ sound: FocusSound)
    func requestNotificationPermission() async -> Bool
    func notify(title: String, body: String)
}

@MainActor
final class SystemFocusAlerter: FocusAlerter {
    /// `UNUserNotificationCenter.current()` raises an exception outside an app bundle.
    private nonisolated var center: UNUserNotificationCenter? {
        Bundle.main.bundleURL.pathExtension == "app" ? .current() : nil
    }

    func play(_ sound: FocusSound) {
        NSSound(named: sound.rawValue)?.play()
    }

    nonisolated func requestNotificationPermission() async -> Bool {
        guard let center else { return false }
        return await (try? center.requestAuthorization(options: [.alert])) ?? false
    }

    func notify(title: String, body: String) {
        guard let center else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        center.add(UNNotificationRequest(identifier: "focus.phase", content: content, trigger: nil))
    }
}
