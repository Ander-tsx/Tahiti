import AppKit

/// Follows the pointer everywhere on screen. Mouse monitors need no permission, unlike keyboard ones.
@MainActor
final class PointerMonitor {
    enum Event {
        /// `carriesItems` is true during a drag and drop session, as opposed to moving a window or selecting text.
        case moved(isButtonDown: Bool, carriesItems: Bool)
        /// The window is nil when the click went to another app.
        case clicked(NSWindow?, isPrimary: Bool)
    }

    private let handler: (Event) -> Void
    private var monitors: [Any] = []
    private var dragCount = NSPasteboard(name: .drag).changeCount

    init(handler: @escaping (Event) -> Void) {
        self.handler = handler
    }

    func start() {
        guard monitors.isEmpty else { return }
        let moves: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseUp]
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
        let global = NSEvent.addGlobalMonitorForEvents(matching: moves.union(clicks)) { [weak self] event in
            self?.handle(event, isLocal: false)
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: moves.union(clicks)) { [weak self] event in
            self?.handle(event, isLocal: true)
            return event
        }
        monitors = [global, local].compactMap(\.self)
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
    }

    private func handle(_ event: NSEvent, isLocal: Bool) {
        switch event.type {
        case .leftMouseDown, .rightMouseDown:
            dragCount = NSPasteboard(name: .drag).changeCount
            handler(.clicked(isLocal ? event.window : nil, isPrimary: event.type == .leftMouseDown))
        case .leftMouseDragged:
            handler(.moved(isButtonDown: true, carriesItems: NSPasteboard(name: .drag).changeCount != dragCount))
        default:
            handler(.moved(isButtonDown: false, carriesItems: false))
        }
    }
}
