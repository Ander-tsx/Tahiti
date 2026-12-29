import Observation

@MainActor
@Observable
public final class IslandState {
    public private(set) var isExpanded = false
    public var selectedModuleID: String?
    /// Keeps the island open while the pointer is elsewhere, for example during a drag or text entry.
    public var isPinned = false

    public init() {}

    public func expand(moduleID: String? = nil) {
        if let moduleID { selectedModuleID = moduleID }
        isExpanded = true
    }

    public func collapse() {
        isPinned = false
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
