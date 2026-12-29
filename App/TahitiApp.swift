import SwiftUI

@main
struct TahitiApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra("Tahiti", systemImage: "sun.horizon.fill") {
            Button("Quit Tahiti") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
    }
}
