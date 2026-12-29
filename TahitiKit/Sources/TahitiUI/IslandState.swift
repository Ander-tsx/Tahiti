import Observation

@MainActor
@Observable
public final class IslandState {
    public private(set) var isExpanded = false
    public var selectedModuleID: String?
    /// Grows with every call to `expand`, so that asking again for an open island is noticed.
    public private(set) var expansionCount = 0
    /// Opens the settings page of a module, or the last visited page. Set by the shell.
    @ObservationIgnored public var openSettings: @MainActor (_ moduleID: String?) -> Void = { _ in }
    /// The module to show when the island opens without a request for a certain one. Nil keeps the last. Set by the
    /// shell.
    @ObservationIgnored public var landingModuleID: @MainActor () -> String? = { nil }
    /// While true, clicks in other windows leave the island open, so that it can be read next to another app.
    /// Collapsing resets it.
    @ObservationIgnored public var ignoresOutsideClicks = false
    private var pinOwners: Set<String> = []

    public init() {}

    /// Keeps the island open while the pointer is elsewhere, for example during a drag or text entry.
    public var isPinned: Bool {
        get { !pinOwners.isEmpty }
        set { setPinned(newValue, by: "") }
    }

    /// Pins with different owners don't undo each other. Collapsing removes them all.
    public func setPinned(_ isPinned: Bool, by owner: String) {
        guard isPinned != pinOwners.contains(owner) else { return }
        if isPinned { pinOwners.insert(owner) } else { pinOwners.remove(owner) }
    }

    public func expand(moduleID: String? = nil) {
        if let id = moduleID ?? (isExpanded ? nil : landingModuleID()) { selectedModuleID = id }
        expansionCount += 1
        isExpanded = true
    }

    public func collapse() {
        pinOwners = []
        ignoresOutsideClicks = false
        isExpanded = false
    }

    public func toggle(moduleID: String? = nil) {
        if isExpanded, moduleID == nil || moduleID == selectedModuleID {
            collapse()
        } else {
            expand(moduleID: moduleID)
        }
    }
}
