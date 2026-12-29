import AppKit
import SwiftUI

/// Drops files on a view the way AppKit does, without a pointer.
@MainActor
public final class FakeDrop: NSObject, @preconcurrency NSDraggingInfo {
    public struct Refused: Error {}

    public let draggingPasteboard = NSPasteboard.withUniqueName()
    public private(set) var draggingDestinationWindow: NSWindow?
    public private(set) var draggingLocation = NSPoint.zero
    public let draggingSequenceNumber = 1
    public let draggingSourceOperationMask: NSDragOperation = [.copy, .generic]
    public let draggingSource: Any? = nil
    public let draggedImage: NSImage? = nil
    public var draggedImageLocation: NSPoint { draggingLocation }
    public var draggingFormation = NSDraggingFormation.default
    public var animatesToDestination = false
    public var numberOfValidItemsForDrop = 1
    public let springLoadingHighlight = NSSpringLoadingHighlight.none

    public init(files: [URL]) {
        super.init()
        draggingPasteboard.writeObjects(files.map { $0 as NSURL })
    }

    /// Drops in the middle of the view, near its top, and waits for the files to arrive.
    /// Dropping runs the event loop, which would crash an asynchronous test.
    public func perform(on view: some View, size: CGSize, until condition: () -> Bool) throws {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: hosting.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        draggingDestinationWindow = window
        draggingLocation = NSPoint(x: size.width / 2, y: size.height - 12)
        guard let target = destination(in: hosting), target.draggingEntered(self) != [],
              target.prepareForDragOperation(self), target.performDragOperation(self)
        else { throw Refused() }
        target.concludeDragOperation(self)
        let deadline = Date(timeIntervalSinceNow: 3)
        while !condition(),
              deadline.timeIntervalSinceNow > 0 { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01)) }
    }

    /// The frontmost view under the pointer that accepts drags.
    private func destination(in view: NSView) -> NSView? {
        guard view.convert(view.bounds, to: nil).contains(draggingLocation) else { return nil }
        for subview in view.subviews.reversed() {
            if let found = destination(in: subview) { return found }
        }
        return view.registeredDraggedTypes.isEmpty ? nil : view
    }

    public func slideDraggedImage(to _: NSPoint) {}
    public func resetSpringLoading() {}

    /// SwiftUI asks AppKit's own dragging object for this.
    @objc(_lastDragDestinationOperation)
    private func lastDragDestinationOperation() -> NSDragOperation { .copy }

    public func enumerateDraggingItems(
        options _: NSDraggingItemEnumerationOptions, for _: NSView?, classes _: [AnyClass],
        searchOptions _: [NSPasteboard.ReadingOptionKey: Any],
        using block: (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void
    ) {
        var stop = ObjCBool(false)
        for (index, item) in (draggingPasteboard.pasteboardItems ?? []).enumerated() where !stop.boolValue {
            block(NSDraggingItem(pasteboardWriter: item), index, &stop)
        }
    }
}
