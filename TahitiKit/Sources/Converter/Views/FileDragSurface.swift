import AppKit
import SwiftUI

/// Drags several files at once, which SwiftUI cannot do.
struct FileDragSurface: NSViewRepresentable {
    let files: [URL]
    let onDragChange: (Bool) -> Void

    func makeNSView(context _: Context) -> FileDragView { FileDragView() }

    func updateNSView(_ view: FileDragView, context _: Context) {
        view.files = files
        view.onDragChange = onDragChange
    }
}

final class FileDragView: NSView, NSDraggingSource {
    private static let iconSide: CGFloat = 56

    var files: [URL] = []
    var onDragChange: (Bool) -> Void = { _ in }
    private var mouseDown: NSEvent?
    /// Leaving the tab mid-drag removes this view, which still has to report the end of the drag.
    private var activeDrag: FileDragView?

    override var mouseDownCanMoveWindow: Bool { false }

    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }

    override func mouseDown(with event: NSEvent) { mouseDown = event }

    override func mouseUp(with _: NSEvent) { mouseDown = nil }

    override func mouseDragged(with event: NSEvent) {
        guard let start = mouseDown, !files.isEmpty else { return }
        let origin = start.locationInWindow
        guard hypot(event.locationInWindow.x - origin.x, event.locationInWindow.y - origin.y) > 4 else { return }
        mouseDown = nil
        let pointer = convert(origin, from: nil)
        let side = Self.iconSide
        let frame = CGRect(x: pointer.x - side / 2, y: pointer.y - side / 2, width: side, height: side)
        let items = files.map { file in
            let item = NSDraggingItem(pasteboardWriter: file as NSURL)
            item.setDraggingFrame(frame, contents: NSWorkspace.shared.icon(forFile: file.path))
            return item
        }
        activeDrag = self
        onDragChange(true)
        beginDraggingSession(with: items, event: start, source: self).draggingFormation = .pile
    }

    /// Only copies, so that the result can be dropped in more than one place.
    func draggingSession(_: NSDraggingSession, sourceOperationMaskFor _: NSDraggingContext) -> NSDragOperation { .copy }

    func draggingSession(_: NSDraggingSession, endedAt _: NSPoint, operation _: NSDragOperation) {
        onDragChange(false)
        activeDrag = nil
    }
}
