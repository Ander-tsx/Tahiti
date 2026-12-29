import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Click and drag handling in AppKit, because SwiftUI can only drag a single file at a time.
struct ClipboardDragSurface: NSViewRepresentable {
    let loadPayload: () async -> ClipboardPayload?
    let dragImage: () -> NSImage?
    let onClick: () -> Void
    let onDragChange: (Bool) -> Void

    func makeNSView(context _: Context) -> ClipboardDragView {
        ClipboardDragView()
    }

    func updateNSView(_ view: ClipboardDragView, context _: Context) {
        view.surface = self
    }
}

final class ClipboardDragView: NSView, NSDraggingSource {
    var surface: ClipboardDragSurface?
    private var payload: ClipboardPayload?
    private var mouseDownEvent: NSEvent?
    /// Switching tabs mid-drag removes this view, which still has to report the end of the drag.
    private var activeDrag: ClipboardDragView?

    override var mouseDownCanMoveWindow: Bool { false }

    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        mouseDownEvent = event
        payload = nil
        Task { payload = await surface?.loadPayload() }
    }

    /// Starts once the payload has arrived, usually before the pointer travels far enough.
    override func mouseDragged(with event: NSEvent) {
        guard let start = mouseDownEvent, let payload else { return }
        let origin = start.locationInWindow
        let distance = hypot(event.locationInWindow.x - origin.x, event.locationInWindow.y - origin.y)
        guard distance > 4 else { return }
        mouseDownEvent = nil
        let items = Self.writers(for: payload).map { writer in
            let item = NSDraggingItem(pasteboardWriter: writer)
            item.setDraggingFrame(bounds, contents: surface?.dragImage())
            return item
        }
        guard !items.isEmpty else { return }
        activeDrag = self
        surface?.onDragChange(true)
        beginDraggingSession(with: items, event: start, source: self).draggingFormation = .pile
    }

    override func mouseUp(with event: NSEvent) {
        let isClick = mouseDownEvent != nil && bounds.contains(convert(event.locationInWindow, from: nil))
        mouseDownEvent = nil
        if isClick { surface?.onClick() }
    }

    func draggingSession(_: NSDraggingSession, sourceOperationMaskFor _: NSDraggingContext) -> NSDragOperation {
        .copy
    }

    func draggingSession(_: NSDraggingSession, endedAt _: NSPoint, operation _: NSDragOperation) {
        payload = nil
        surface?.onDragChange(false)
        activeDrag = nil
    }

    /// Finder ignores raw image data, so images are also offered as a file.
    static func writers(for payload: ClipboardPayload) -> [any NSPasteboardWriting] {
        let hasFileOrText = payload.data(ofType: [ClipboardTypes.fileURL, ClipboardTypes.utf8Text]) != nil
        guard payload.entries.count == 1, !hasFileOrText, let promise = ImageFilePromise(payload: payload) else {
            return payload.pasteboardItems()
        }
        return [promise]
    }
}

final class ImageFilePromise: NSFilePromiseProvider {
    private var payload: ClipboardPayload?
    private var writer: ImageFileWriter?

    convenience init?(payload: ClipboardPayload) {
        guard let image = payload.entries.joined().first(where: { ClipboardTypes.images.contains($0.type) }),
              let type = UTType(image.type)
        else { return nil }
        let writer = ImageFileWriter(data: image.data, type: type)
        self.init(fileType: image.type, delegate: writer)
        self.payload = payload
        self.writer = writer
    }

    override func writableTypes(for pasteboard: NSPasteboard) -> [NSPasteboard.PasteboardType] {
        let raw = payload?.entries.joined().map { NSPasteboard.PasteboardType($0.type) } ?? []
        return raw + super.writableTypes(for: pasteboard)
    }

    override func writingOptions(
        forType type: NSPasteboard.PasteboardType, pasteboard: NSPasteboard
    ) -> NSPasteboard.WritingOptions {
        payload?.data(ofType: [type.rawValue]) == nil ? super.writingOptions(forType: type, pasteboard: pasteboard) : []
    }

    override func pasteboardPropertyList(forType type: NSPasteboard.PasteboardType) -> Any? {
        payload?.data(ofType: [type.rawValue]) ?? super.pasteboardPropertyList(forType: type)
    }
}

final class ImageFileWriter: NSObject, NSFilePromiseProviderDelegate {
    private let data: Data
    private let type: UTType

    init(data: Data, type: UTType) {
        self.data = data
        self.type = type
    }

    func filePromiseProvider(_: NSFilePromiseProvider, fileNameForType _: String) -> String {
        "\(String(localized: "Copied Image")).\(type.preferredFilenameExtension ?? "png")"
    }

    nonisolated func filePromiseProvider(
        _: NSFilePromiseProvider, writePromiseTo url: URL, completionHandler: @escaping ((any Error)?) -> Void
    ) {
        do {
            try data.write(to: url)
            completionHandler(nil)
        } catch {
            completionHandler(error)
        }
    }
}
