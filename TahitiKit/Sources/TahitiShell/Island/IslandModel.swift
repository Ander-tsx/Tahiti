import Observation
import SwiftUI
import TahitiCore
import TahitiUI

/// What the island shows and how large it is. Drives both the views and hit testing.
@MainActor
@Observable
final class IslandModel {
    let registry: ModuleRegistry
    let context: ModuleContext
    var geometry: IslandGeometry
    var isHovered = false
    /// Set by the shell.
    var updater: (any AppUpdater)?
    /// Tabs in the bar. The rest are one click away, so that the bar stays readable.
    var tabLimit = ShellSettings().tabLimit
    private var slotWidths: [HorizontalEdge: CGFloat] = [:]
    @ObservationIgnored var openSettings: () -> Void = {}
    @ObservationIgnored var clicked: () -> Void = {}

    init(registry: ModuleRegistry, context: ModuleContext, geometry: IslandGeometry) {
        self.registry = registry
        self.context = context
        self.geometry = geometry
    }

    var mode: IslandMode {
        if context.island.isExpanded { return .expanded(contentHeight: contentHeight) }
        if let notice = context.notices.current { return .notice(contentWidth: NoticeMetrics.width(of: notice)) }
        if let featured = registry.featured {
            return .activity(
                leading: slotWidths[.leading] ?? 0, trailing: slotWidths[.trailing] ?? 0,
                hasCaption: featured.activity.caption != nil
            )
        }
        return .idle
    }

    var layout: IslandLayout { geometry.layout(for: mode) }

    var contentHeight: CGFloat {
        geometry.contentHeight(
            showsAllFeatures
                ? FeatureLauncher.height(count: launcherFeatures.count)
                : selectedModule?.contentHeight ?? IslandMetrics.promptHeight
        )
    }

    var selectedModule: (any IslandModule)? {
        showsAllFeatures ? nil : registry.selection(for: context.island.selectedModuleID)
    }

    var home: HomeModule? { registry.module(id: HomeModule.id) as? HomeModule }

    /// The first features in the user's order, and the open one when it is not among them.
    var tabs: [ModuleDescriptor] {
        let enabled = registry.enabled.map(\.descriptor)
        let tabs = Array(enabled.prefix(tabLimit))
        guard let selected = selectedModule?.descriptor, !tabs.contains(selected) else { return tabs }
        return tabs + [selected]
    }

    var hasMoreFeatures: Bool { registry.enabled.count > tabLimit }
    var showsAllFeatures: Bool { hasMoreFeatures && context.island.selectedModuleID == FeatureLauncher.id }
    var launcherFeatures: [ModuleDescriptor] {
        registry.enabled.map(\.descriptor).filter { $0.id != HomeModule.id }
    }

    func setSlotWidth(_ width: CGFloat, at edge: HorizontalEdge) {
        if slotWidths[edge] != width { slotWidths[edge] = width }
    }

    func receive(_ files: [URL]) -> Bool {
        let files = files.filter(\.isFileURL)
        guard !files.isEmpty, let receiver = registry.fileReceiver else { return false }
        receiver.receive(files)
        context.island.expand(moduleID: receiver.descriptor.id)
        return true
    }

    func select(_ id: String) {
        context.island.selectedModuleID = id
    }

    func update() {
        context.island.collapse()
        updater?.check()
    }

    func selectNeighbor(_ direction: SwipeTracker.Direction) {
        let ids = tabs.map(\.id)
        guard let selected = selectedModule?.descriptor.id, let index = ids.firstIndex(of: selected) else { return }
        let target = direction == .next ? index + 1 : index - 1
        if ids.indices.contains(target) { select(ids[target]) }
    }
}
