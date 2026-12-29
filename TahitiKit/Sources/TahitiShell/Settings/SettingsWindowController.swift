import AppKit
import SwiftUI
import TahitiUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let model: SettingsModel
    private let hotKeys: HotKeyCenter
    private var window: NSWindow?
    private var title: ObservationLoop<String>?

    init(model: SettingsModel, hotKeys: HotKeyCenter) {
        self.model = model
        self.hotKeys = hotKeys
    }

    func show(_ page: SettingsPage?) {
        if let page { model.page = page }
        model.loginItem.refresh()
        let window = window ?? makeWindow()
        self.window = window
        WindowPresenter.present(window)
    }

    func windowDidBecomeKey(_: Notification) {
        model.loginItem.refresh()
    }

    func windowWillClose(_: Notification) {
        title?.cancel()
        WindowPresenter.returnFocus(closing: window)
        window = nil
    }

    private func makeWindow() -> NSWindow {
        let window = WindowPresenter.makeWindow(
            SettingsView(model: model).environment(\.hotKeys, hotKeys),
            size: CGSize(width: 720, height: 560),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        )
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unified
        title = ObservationLoop { [model] in
            model.title
        } apply: { [weak window] in
            window?.title = $0
        }
        window.contentMinSize = CGSize(width: 640, height: 420)
        window.delegate = self
        return window
    }
}
