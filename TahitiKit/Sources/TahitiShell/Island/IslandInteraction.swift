/// Decides when the island opens and closes. Time and side effects belong to the caller.
struct IslandInteraction: Equatable {
    enum Phase: Equatable {
        case closed, opening, open, closing
    }

    enum Event: Equatable {
        case pointerEntered, pointerExited
        /// The pointer arrived carrying something to drop, which needs an open island even in click mode.
        case dragEntered
        case delayElapsed
        case islandClicked, outsideClicked, escapePressed
        /// The island was opened, or asked to show another module, by a shortcut, a menu or a module.
        case openedExternally
        case closedExternally
        case holdChanged(Bool)
    }

    enum Command: Equatable {
        case startOpenDelay, startCloseDelay, cancelDelay
        case expand, collapse
    }

    var opensOnHover = true
    private(set) var phase = Phase.closed
    private(set) var isPointerInside = false
    private(set) var isHeld = false
    /// An island opened from the keyboard ignores the pointer until it has entered once.
    private(set) var awaitsPointer = false
    /// False while the island is open just because the pointer rested on it.
    private(set) var wasOpenedDeliberately = false

    var isOpen: Bool { phase == .open || phase == .closing }

    mutating func handle(_ event: Event) -> [Command] {
        switch event {
        case .pointerEntered: pointerEntered(opens: opensOnHover)
        case .dragEntered: pointerEntered(opens: true)
        case .pointerExited: pointerExited()
        case .delayElapsed: delayElapsed()
        case .islandClicked: islandClicked()
        case .outsideClicked, .escapePressed: dismiss()
        case .openedExternally: openedExternally()
        case .closedExternally: close()
        case let .holdChanged(isHeld): holdChanged(isHeld)
        }
    }

    private mutating func pointerEntered(opens: Bool) -> [Command] {
        isPointerInside = true
        awaitsPointer = false
        switch phase {
        case .closed where opens:
            phase = .opening
            return [.startOpenDelay]
        case .closing:
            phase = .open
            return [.cancelDelay]
        default:
            return []
        }
    }

    private mutating func islandClicked() -> [Command] {
        guard isOpen else { return open(deliberately: true) + [.expand] }
        wasOpenedDeliberately = true
        guard phase == .closing else { return [] }
        phase = .open
        return [.cancelDelay]
    }

    private mutating func pointerExited() -> [Command] {
        isPointerInside = false
        if phase == .opening { return close() }
        return closeWhenAbandoned()
    }

    private mutating func holdChanged(_ isHeld: Bool) -> [Command] {
        self.isHeld = isHeld
        if isHeld, phase == .closing {
            phase = .open
            return [.cancelDelay]
        }
        return closeWhenAbandoned()
    }

    private mutating func closeWhenAbandoned() -> [Command] {
        guard phase == .open, !isPointerInside, !awaitsPointer, !isHeld else { return [] }
        phase = .closing
        return [.startCloseDelay]
    }

    private mutating func delayElapsed() -> [Command] {
        switch phase {
        case .opening: open(deliberately: false) + [.expand]
        case .closing: dismiss()
        case .closed, .open: []
        }
    }

    private mutating func openedExternally() -> [Command] {
        awaitsPointer = !isPointerInside
        return open(deliberately: true)
    }

    private mutating func open(deliberately: Bool) -> [Command] {
        phase = .open
        wasOpenedDeliberately = deliberately
        return [.cancelDelay]
    }

    private mutating func dismiss() -> [Command] {
        isOpen ? close() + [.collapse] : close()
    }

    private mutating func close() -> [Command] {
        phase = .closed
        awaitsPointer = false
        wasOpenedDeliberately = false
        return [.cancelDelay]
    }
}
