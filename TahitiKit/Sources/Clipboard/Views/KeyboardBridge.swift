import AppKit
import SwiftUI

/// Sees keys before the search field does, only while the island window is key.
struct KeyboardBridge: NSViewRepresentable {
    let wantsFocus: Bool
    let onKey: (NSEvent) -> Bool
    let onKeyWindowChange: (Bool) -> Void

    func makeNSView(context _: Context) -> KeyboardBridgeView {
        KeyboardBridgeView()
    }

    func updateNSView(_ view: KeyboardBridgeView, context _: Context) {
        view.onKey = onKey
        view.onKeyWindowChange = onKeyWindowChange
        view.wantsFocus = wantsFocus
        view.focusIfNeeded()
    }

    static func dismantleNSView(_ view: KeyboardBridgeView, coordinator _: ()) {
        view.disconnect()
    }
}

final class KeyboardBridgeView: NSView {
    var onKey: ((NSEvent) -> Bool)?
    var onKeyWindowChange: ((Bool) -> Void)?
    var wantsFocus = false
    private var monitor: Any?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        disconnect()
        guard let window else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.window, !isComposingText, onKey?(event) == true else { return event }
            return nil
        }
        let center = NotificationCenter.default
        center.addObserver(
            self,
            selector: #selector(becameKey),
            name: NSWindow.didBecomeKeyNotification,
            object: window
        )
        center.addObserver(
            self,
            selector: #selector(resignedKey),
            name: NSWindow.didResignKeyNotification,
            object: window
        )
        focusIfNeeded()
    }

    func focusIfNeeded() {
        guard wantsFocus, let window else { return }
        wantsFocus = false
        // Outside the current SwiftUI update, which must not change state.
        DispatchQueue.main.async { [weak self] in
            window.makeKey()
            if window.isKeyWindow, let field = window.contentView?.firstTextField { window.makeFirstResponder(field) }
            self?.onKeyWindowChange?(window.isKeyWindow)
        }
    }

    func disconnect() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            NotificationCenter.default.removeObserver(self, name: name, object: nil)
        }
    }

    /// Input methods use Return and the arrows to choose candidates.
    private var isComposingText: Bool {
        (window?.firstResponder as? NSTextView)?.hasMarkedText() ?? false
    }

    @objc private func becameKey() {
        onKeyWindowChange?(true)
    }

    @objc private func resignedKey() {
        onKeyWindowChange?(false)
    }
}

private extension NSView {
    var firstTextField: NSTextField? {
        for view in subviews {
            if let field = view as? NSTextField, field.isEditable { return field }
            if let field = view.firstTextField { return field }
        }
        return nil
    }
}
