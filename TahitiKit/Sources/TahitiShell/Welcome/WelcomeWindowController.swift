import AppKit
import SwiftUI

@MainActor
final class WelcomeWindowController: NSObject, NSWindowDelegate {
    private let model: SettingsModel
    private var window: NSWindow?

    init(model: SettingsModel) {
        self.model = model
    }

    func showOnce() {
        guard !model.preferences.hasShownWelcome else { return }
        model.preferences.hasShownWelcome = true
        let window = WindowPresenter.makeWindow(
            WelcomeView(model: model) { [weak self] in self?.window?.close() },
            size: WelcomeView.size,
            styleMask: [.titled, .closable, .fullSizeContentView],
            coversTitleBar: true
        )
        window.title = String(localized: "Welcome to Tahiti")
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.delegate = self
        self.window = window
        WindowPresenter.present(window)
    }

    func windowWillClose(_: Notification) {
        WindowPresenter.returnFocus(closing: window)
        window = nil
    }
}
