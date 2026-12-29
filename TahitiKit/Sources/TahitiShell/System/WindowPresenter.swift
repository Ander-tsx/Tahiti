import AppKit
import SwiftUI

/// Shows ordinary windows from an app that has no Dock icon and is rarely active.
@MainActor
enum WindowPresenter {
    static func makeWindow(
        _ content: some View, size: CGSize, styleMask: NSWindow.StyleMask, coversTitleBar: Bool = false
    ) -> NSWindow {
        let hosting = NSHostingController(rootView: content)
        if coversTitleBar { hosting.safeAreaRegions = [] }
        let window = NSWindow(contentViewController: hosting)
        window.styleMask = styleMask
        window.isReleasedWhenClosed = false
        window.collectionBehavior.insert(.moveToActiveSpace)
        window.setContentSize(size)
        window.center()
        return window
    }

    static func present(_ window: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }
}
