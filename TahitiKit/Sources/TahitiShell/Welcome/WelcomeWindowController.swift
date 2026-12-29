import AppKit
import SwiftUI

@MainActor
final class WelcomeWindowController: NSObject, NSWindowDelegate {
    private let model: SettingsModel
    private let onFinish: () -> Void
    private var window: NSWindow?

    init(model: SettingsModel, onFinish: @escaping () -> Void) {
        self.model = model
        self.onFinish = onFinish
    }

    func showOnce() {
        guard !model.preferences.hasShownWelcome else { return }
        model.preferences.hasShownWelcome = true
        show(isFirstRun: true)
    }

    func show() { show(isFirstRun: false) }

    private func show(isFirstRun: Bool) {
        if let window {
            WindowPresenter.present(window)
            return
        }
        let welcome = WelcomeModel(settings: model, isFirstRun: isFirstRun)
        let window = WindowPresenter.makeWindow(
            WelcomeView(model: welcome) { [weak self] in
                self?.window?.close()
                self?.onFinish()
            },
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
