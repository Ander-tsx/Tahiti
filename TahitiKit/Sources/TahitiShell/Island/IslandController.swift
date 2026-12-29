import AppKit
import Combine
import SwiftUI
import TahitiUI

/// Connects the island window to the pointer, the screens and the shared island state.
@MainActor
final class IslandController {
    static let closeGrace: Duration = .milliseconds(350)
    private static let morphDuration: Duration = .milliseconds(600)
    private static let escapeID = "shell.escape"
    private static let escapeKey = KeyCombo(keyCode: 53, modifiers: 0)

    struct Request: Equatable {
        var isExpanded: Bool
        var expansionCount: Int
    }

    let model: IslandModel
    private let preferences: ShellPreferences
    private let context: ModuleContext
    private var panel: IslandPanel?
    private var interaction = IslandInteraction()
    private var swipes = SwipeTracker()
    private var delay: Task<Void, Never>?
    private var visibility: Task<Void, Never>?
    private var isCoveredByFullScreen = false
    private var isMenuOpen = false
    /// Falls behind the island's own count when a shortcut, a menu or a module asks to open it.
    private var handledExpansions = 0
    private var dragTracking: Task<Void, Never>?
    /// Kept because working out the layout asks every module for its activity, too much for each pointer event.
    private var layout: IslandLayout?
    private var pointerHold = PointerHold()
    private var hasEscapeKey = false
    /// The module to show when the island opens for a drag that carries files.
    private var dragDestination: String?
    private var scrollMonitor: Any?
    private var cancellables: Set<AnyCancellable> = []
    private var stopObserving: [() -> Void] = []
    private lazy var pointer = PointerMonitor { [weak self] in self?.pointerEvent($0) }

    private var island: IslandState { context.island }
    private var settings: ShellSettings { preferences.settings }

    init(registry: ModuleRegistry, context: ModuleContext, preferences: ShellPreferences) {
        self.context = context
        self.preferences = preferences
        let screen = Self.currentScreen(for: preferences.settings.display)
        model = IslandModel(registry: registry, context: context, geometry: Self.geometry(
            for: screen, appearance: preferences.settings.appearance
        ))
        model.clicked = { [weak self] in self?.send(.islandClicked) }
    }

    func start() {
        let panel = IslandPanel(rootView: IslandRootView(model: model))
        panel.mayTakeKeyboard = { [weak self] in self?.mayTakeKeyboard ?? false }
        panel.onCancel = { [weak self] in self?.send(.escapePressed) }
        self.panel = panel
        observeState()
        observeSystem()
        pointer.start()
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            self?.scrolled(event)
            return event
        }
        refreshScreen()
    }

    func stop() {
        stopObserving.forEach { $0() }
        stopObserving = []
        cancellables = []
        pointer.stop()
        if let scrollMonitor { NSEvent.removeMonitor(scrollMonitor) }
        scrollMonitor = nil
        delay?.cancel()
        visibility?.cancel()
        dragTracking?.cancel()
        context.hotKeys.unregister(id: Self.escapeID)
        panel?.orderOut(nil)
        panel = nil
    }
}

// MARK: - Interaction

private extension IslandController {
    func send(_ event: IslandInteraction.Event) {
        for command in interaction.handle(event) { perform(command) }
        updateEscapeKey()
    }

    func perform(_ command: IslandInteraction.Command) {
        switch command {
        case .startOpenDelay: schedule(after: .seconds(settings.hoverDelay))
        case .startCloseDelay: schedule(after: Self.closeGrace)
        case .cancelDelay: delay?.cancel()
        case .expand:
            if settings.playsHaptics {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
            island.expand(moduleID: dragDestination)
            dragDestination = nil
            handledExpansions = island.expansionCount
        case .collapse: island.collapse()
        }
    }

    func schedule(after duration: Duration) {
        delay?.cancel()
        delay = Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            self?.send(.delayElapsed)
        }
    }

    func pointerEvent(_ event: PointerMonitor.Event) {
        switch event {
        case let .moved(isButtonDown, carriesItems):
            followPointerAcrossScreens()
            trackPointer(mayEnter: !isButtonDown || carriesItems, carriesItems: carriesItems)
        case let .clicked(window?, isPrimary):
            // Menus handle their own clicks.
            if isMenuOpen { return }
            if !isIslandWindow(window) {
                clickedOutside()
            } else if isPrimary || interaction.isOpen {
                send(.islandClicked)
            }
        case .clicked(nil, _):
            // Clicks on the strip above a floating island never reach it, but still mean the island.
            if zoneUnderPointer != .outside, !interaction.isOpen { send(.islandClicked) } else { clickedOutside() }
        }
    }

    func clickedOutside() {
        if !island.ignoresOutsideClicks { send(.outsideClicked) }
    }

    var zoneUnderPointer: IslandHitTester.Zone {
        guard panel?.isVisible == true else { return .outside }
        return pointerHold.zone(at: NSEvent.mouseLocation, geometry: model.geometry, layout: layout ?? model.layout)
    }

    /// Popovers and sheets opened from the island belong to it.
    func isIslandWindow(_ window: NSWindow) -> Bool {
        sequence(first: window) { $0.parent ?? $0.sheetParent }.contains { $0 === panel }
    }

    func trackPointer(mayEnter: Bool = true, carriesItems: Bool = false) {
        let zone = zoneUnderPointer
        let ignoresPointer = zone != .surface
        if panel?.ignoresMouseEvents != ignoresPointer { panel?.ignoresMouseEvents = ignoresPointer }
        let isInside = zone != .outside
        guard isInside != interaction.isPointerInside, mayEnter || !isInside else { return }
        model.isHovered = isInside
        dragDestination = isInside && carriesItems && !interaction.isOpen && carriesFiles
            ? model.registry.fileReceiver?.descriptor.id : nil
        if isInside {
            send(carriesItems ? .dragEntered : .pointerEntered)
        } else {
            send(.pointerExited)
        }
    }

    var carriesFiles: Bool {
        NSPasteboard(name: .drag).availableType(from: [.fileURL]) != nil
    }

    /// Mouse monitors may stay silent during a drag that starts in the island, yet the window has to let go of the
    /// pointer as soon as it leaves the surface so that the item can be dropped right next to it.
    func followDrag() {
        dragTracking?.cancel()
        guard island.isPinned, NSEvent.pressedMouseButtons != 0 else { return }
        dragTracking = Task { [weak self] in
            while !Task.isCancelled, NSEvent.pressedMouseButtons != 0 {
                self?.trackPointer()
                try? await Task.sleep(for: .milliseconds(30))
            }
            if !Task.isCancelled { self?.trackPointer() }
        }
    }

    /// Content shown just by hovering must not take the keyboard away from the app in use.
    var mayTakeKeyboard: Bool {
        // A request from outside the pointer logic expands the island slightly before the interaction learns of it.
        island.isExpanded && (interaction.wasOpenedDeliberately || island.expansionCount != handledExpansions)
    }

    /// The panel is rarely key, so Escape is borrowed system-wide while a deliberately opened island is on screen.
    func updateEscapeKey() {
        let needsKey = interaction.isOpen && interaction.wasOpenedDeliberately && !isMenuOpen
            && panel?.isKeyWindow != true
        guard needsKey != hasEscapeKey else { return }
        hasEscapeKey = needsKey
        if needsKey {
            context.hotKeys.register(Self.escapeKey, id: Self.escapeID) { [weak self] in self?.send(.escapePressed) }
        } else {
            context.hotKeys.unregister(id: Self.escapeID)
        }
    }

    func scrolled(_ event: NSEvent) {
        guard
            event.window === panel, island.isExpanded, event.momentumPhase.isEmpty,
            let phase = SwipeTracker.Phase(event.phase),
            phase != .began || !isOverHorizontalScroller(event)
        else { return }
        let delta = CGVector(dx: event.scrollingDeltaX, dy: event.scrollingDeltaY)
        if let direction = swipes.handle(phase, delta: delta) { model.selectNeighbor(direction) }
    }

    /// Content that scrolls sideways keeps the gesture for itself.
    func isOverHorizontalScroller(_ event: NSEvent) -> Bool {
        guard let content = panel?.contentView else { return false }
        var view = content.hitTest(event.locationInWindow)
        while let current = view {
            if let scroll = current as? NSScrollView, let document = scroll.documentView,
               document.frame.width > scroll.contentSize.width + 1 { return true }
            view = current.superview
        }
        return false
    }
}

// MARK: - Observation

private extension IslandController {
    var currentRequest: Request {
        Request(isExpanded: island.isExpanded, expansionCount: island.expansionCount)
    }

    func observeState() {
        observe { [weak self] in
            self?.currentRequest
        } apply: { [weak self] in
            self?.requestChanged($0)
        }
        observe { [island] in
            island.isPinned
        } apply: { [weak self] _ in
            self?.holdChanged()
            self?.followDrag()
        }
        observe { [model] in
            model.layout
        } apply: { [weak self] in
            self?.layoutChanged($0)
        }
        observe { [preferences] in
            preferences.settings
        } apply: { [weak self] in
            self?.interaction.opensOnHover = $0.openTrigger == .hover
            self?.model.tabLimit = $0.tabLimit
            self?.refreshScreen()
        }
    }

    func observe<Value: Equatable>(_ value: @escaping () -> Value, apply: @escaping (Value) -> Void) {
        let loop = ObservationLoop(value, apply: apply)
        stopObserving.append(loop.cancel)
    }

    func requestChanged(_ request: Request?) {
        guard let request else { return }
        if request.isExpanded {
            if request.expansionCount != handledExpansions { send(.openedExternally) }
            updateVisibility()
        } else {
            if interaction.isOpen { send(.closedExternally) }
            panel?.releaseKeyboard()
            recheckFullScreenSoon()
        }
        handledExpansions = request.expansionCount
    }

    /// A notice growing under a resting pointer must not open the island; the next movement will.
    func layoutChanged(_ layout: IslandLayout) {
        if let old = self.layout, island.isExpanded {
            pointerHold.shrink(from: old, to: layout, geometry: model.geometry, pointer: NSEvent.mouseLocation)
        } else {
            pointerHold = PointerHold()
        }
        self.layout = layout
        trackPointer(mayEnter: island.isExpanded)
    }

    func holdChanged() {
        send(.holdChanged(island.isPinned || isMenuOpen))
    }

    func observeSystem() {
        let center = NotificationCenter.default
        center.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.refreshScreen() }
            .store(in: &cancellables)
        // Menus opened from the island extend beyond it, so the pointer has to leave to use them.
        center.publisher(for: NSMenu.didBeginTrackingNotification)
            .sink { [weak self] _ in self?.menuChanged(isOpen: true) }
            .store(in: &cancellables)
        center.publisher(for: NSMenu.didEndTrackingNotification)
            .sink { [weak self] _ in self?.menuChanged(isOpen: false) }
            .store(in: &cancellables)
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            center.publisher(for: name, object: panel)
                .sink { [weak self] _ in self?.updateEscapeKey() }
                .store(in: &cancellables)
        }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.publisher(for: NSWorkspace.activeSpaceDidChangeNotification)
            .merge(with: workspace.publisher(for: NSWorkspace.didActivateApplicationNotification))
            .sink { [weak self] _ in self?.fullScreenMayHaveChanged() }
            .store(in: &cancellables)
    }

    func menuChanged(isOpen: Bool) {
        isMenuOpen = isOpen
        holdChanged()
    }
}

// MARK: - Screens

private extension IslandController {
    static func currentScreen(for preference: DisplayPreference) -> ScreenInfo? {
        NSScreen.screens.map(\.info).preferred(preference, pointer: NSEvent.mouseLocation)
    }

    static func geometry(for screen: ScreenInfo?, appearance: IslandAppearance) -> IslandGeometry {
        IslandGeometry(
            screen: screen ?? ScreenInfo(id: 0, frame: .zero),
            appearance: appearance,
            defaultBarHeight: NSStatusBar.system.thickness
        )
    }

    func refreshScreen() {
        guard let screen = Self.currentScreen(for: settings.display) else {
            panel?.orderOut(nil)
            return
        }
        let geometry = Self.geometry(for: screen, appearance: settings.appearance)
        if geometry != model.geometry { model.geometry = geometry }
        if panel?.frame != geometry.windowFrame { panel?.setFrame(geometry.windowFrame, display: true) }
        fullScreenMayHaveChanged()
        trackPointer()
    }

    func followPointerAcrossScreens() {
        guard settings.display == .pointer, !interaction.isOpen else { return }
        if !model.geometry.screen.frame.containsInclusive(NSEvent.mouseLocation) { refreshScreen() }
    }

    func fullScreenMayHaveChanged() {
        checkFullScreen()
        recheckFullScreenSoon()
    }

    /// Windows settle a moment after the space changes, and a closing island needs time to finish its animation.
    func recheckFullScreenSoon() {
        visibility?.cancel()
        visibility = Task { [weak self] in
            try? await Task.sleep(for: Self.morphDuration)
            guard !Task.isCancelled else { return }
            self?.checkFullScreen()
        }
    }

    func checkFullScreen() {
        isCoveredByFullScreen = settings.hidesInFullScreen && FullScreenDetector.isFullScreen(model.geometry.screen)
        updateVisibility()
    }

    func updateVisibility() {
        guard let panel else { return }
        let shouldShow = !isCoveredByFullScreen || island.isExpanded
        if shouldShow, !panel.isVisible {
            panel.orderFrontRegardless()
        } else if !shouldShow, panel.isVisible {
            panel.orderOut(nil)
        }
    }
}

private extension SwipeTracker.Phase {
    init?(_ phase: NSEvent.Phase) {
        switch phase {
        case .began: self = .began
        case .changed: self = .changed
        case .ended, .cancelled: self = .ended
        default: return nil
        }
    }
}
