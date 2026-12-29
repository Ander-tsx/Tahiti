import AppKit

/// Tahiti manages its own windows, so it runs a plain AppKit application instead of SwiftUI scenes.
@main
enum TahitiApp {
    @MainActor
    static func main() {
        let delegate = AppDelegate()
        NSApplication.shared.delegate = delegate
        withExtendedLifetime(delegate) {
            NSApplication.shared.run()
        }
    }
}
