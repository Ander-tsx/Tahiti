import AppKit
import SwiftUI

/// Floats above the menu bar and takes the keyboard only while a text field needs it.
final class IslandPanel: NSPanel {
    /// Content that appears just because the pointer passed by must not take the keyboard from the app in use.
    var mayTakeKeyboard: () -> Bool = { false }
    var onCancel: () -> Void = {}

    init(rootView: some View) {
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        isMovable = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        canHide = false
        becomesKeyOnlyIfNeeded = true
        acceptsMouseMovedEvents = true
        ignoresMouseEvents = true
        animationBehavior = .none
        appearance = NSAppearance(named: .darkAqua)
        title = "Tahiti"

        let hosting = IslandHostingView(rootView: rootView)
        hosting.sizingOptions = []
        hosting.safeAreaRegions = []
        contentView = hosting
    }

    override var canBecomeKey: Bool { mayTakeKeyboard() }
    override var canBecomeMain: Bool { false }

    /// AppKit would otherwise push the panel below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to _: NSScreen?) -> NSRect { frameRect }

    /// AppKit picks a text field by itself whenever the panel comes to the front, so one is only accepted when the
    /// panel can also become key. Otherwise the field would look focused, and hold the island open, without a keyboard.
    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        let isText = responder is NSText || responder is NSTextField
        if isText, !isKeyWindow, !canBecomeKey { return false }
        let isAccepted = super.makeFirstResponder(responder)
        if isAccepted, isText, !isKeyWindow { makeKey() }
        return isAccepted
    }

    override func cancelOperation(_: Any?) {
        onCancel()
    }

    /// Hands the keyboard back to the active app, which only happens when a key panel leaves the screen.
    func releaseKeyboard() {
        guard isKeyWindow else { return }
        _ = makeFirstResponder(nil)
        orderOut(nil)
        orderFrontRegardless()
    }
}

private final class IslandHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }
}
