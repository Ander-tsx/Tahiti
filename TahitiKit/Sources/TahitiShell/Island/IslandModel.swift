import Observation
import SwiftUI
import TahitiUI

/// What the island shows and how large it is. Drives both the views and hit testing.
@MainActor
@Observable
final class IslandModel {
    let registry: ModuleRegistry
    let context: ModuleContext
    var geometry: IslandGeometry
    var isHovered = false
    private var slotWidths: [HorizontalEdge: CGFloat] = [:]
    @ObservationIgnored var openSettings: () -> Void = {}
    @ObservationIgnored var clicked: () -> Void = {}

    init(registry: ModuleRegistry, context: ModuleContext, geometry: IslandGeometry) {
        self.registry = registry
        self.context = context
        self.geometry = geometry
    }

    var mode: IslandMode {
        if context.island.isExpanded { return .expanded }
        if let notice = context.notices.current { return .notice(contentWidth: NoticeMetrics.width(of: notice)) }
        if registry.featured != nil {
            return .activity(leading: slotWidths[.leading] ?? 0, trailing: slotWidths[.trailing] ?? 0)
        }
        return .idle
    }

    var layout: IslandLayout { geometry.layout(for: mode) }

    var selectedModule: (any IslandModule)? {
        registry.selection(for: context.island.selectedModuleID)
    }

    func setSlotWidth(_ width: CGFloat, at edge: HorizontalEdge) {
        if slotWidths[edge] != width { slotWidths[edge] = width }
    }

    func select(_ id: String) {
        context.island.selectedModuleID = id
    }

    func selectNeighbor(_ direction: SwipeTracker.Direction) {
        let ids = registry.enabled.map(\.descriptor.id)
        guard let selected = selectedModule?.descriptor.id, let index = ids.firstIndex(of: selected) else { return }
        let target = direction == .next ? index + 1 : index - 1
        if ids.indices.contains(target) { select(ids[target]) }
    }
}
