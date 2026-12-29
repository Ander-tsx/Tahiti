import AppKit
import SwiftUI

/// Reports scrolling over its area as a change in level, without intercepting clicks.
struct ScrollReader: NSViewRepresentable {
    let onScroll: (Double) -> Void

    func makeNSView(context _: Context) -> ScrollReaderView {
        ScrollReaderView()
    }

    func updateNSView(_ view: ScrollReaderView, context _: Context) {
        view.onScroll = onScroll
    }
}

final class ScrollReaderView: NSView {
    var onScroll: (Double) -> Void = { _ in }
    private var monitor: Any?

    override func hitTest(_: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        guard window != nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            self?.handle(event) == true ? nil : event
        }
    }

    private func handle(_ event: NSEvent) -> Bool {
        guard event.window === window, bounds.contains(convert(event.locationInWindow, from: nil)) else { return false }
        guard event.momentumPhase.isEmpty else { return true }
        let change = Self.levelChange(
            deltaX: event.scrollingDeltaX, deltaY: event.scrollingDeltaY,
            isPrecise: event.hasPreciseScrollingDeltas, isNatural: event.isDirectionInvertedFromDevice
        )
        if change != 0 { onScroll(change) }
        return true
    }

    /// Moving the fingers up or right raises the level, whatever the scroll direction setting is.
    static func levelChange(deltaX: Double, deltaY: Double, isPrecise: Bool, isNatural: Bool) -> Double {
        let delta = abs(deltaX) > abs(deltaY) ? deltaX : -deltaY
        return (isNatural ? delta : -delta) * (isPrecise ? 0.004 : 0.03)
    }
}
