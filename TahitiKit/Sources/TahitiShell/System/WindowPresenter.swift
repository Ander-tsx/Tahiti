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

    /// Without a Dock icon, the app would stay active after its last window closes and keep the keyboard to itself.
    /// Hiding hands focus back to the previous app; the island opts out of being hidden.
    static func returnFocus(closing window: NSWindow?) {
        let hasOtherWindows = NSApp.windows.contains {
            $0 !== window && $0.styleMask.contains(.titled) && ($0.isVisible || $0.isMiniaturized)
        }
        if NSApp.isActive, !hasOtherWindows { NSApp.hide(nil) }
    }
}
