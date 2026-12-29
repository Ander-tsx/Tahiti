import Observation
import SwiftUI
import TahitiCore
import TahitiUI

/// A widget is identified by its feature, so each feature appears once.
struct HomeWidget: Codable, Equatable, Identifiable {
    let id: String
    var size: WidgetSize
}

/// The first tab: widgets of the features people use most, arranged by them.
@MainActor
@Observable
final class HomeModule: IslandModule {
    static let id = "home"
    static let shelfHeight: CGFloat = 28
    private static let widgetsKey = "home.widgets"
    private static let opensFirstKey = "home.opensFirst"
    private static let editPin = "home.edit"
    private static let suggested = [
        HomeWidget(id: "media", size: .large), HomeWidget(id: "keep-awake", size: .small),
        HomeWidget(id: "alerts", size: .small), HomeWidget(id: "quick-actions", size: .medium),
    ]

    let descriptor = ModuleDescriptor(
        id: HomeModule.id,
        title: String(localized: "Home"),
        summary: String(localized: "Widgets of the features you use most, in the sizes you like."),
        symbolName: "house.fill"
    )

    /// Includes widgets of features that are off, which return with their feature.
    private var saved: [HomeWidget] {
        didSet { context.preferences.save(saved, for: Self.widgetsKey) }
    }

    private(set) var isEditing = false
    /// Whether opening the island always shows Home instead of the last tab.
    var opensFirst: Bool {
        didSet { context.preferences.save(opensFirst, for: Self.opensFirstKey) }
    }

    @ObservationIgnored var isFeatureOn: @MainActor (String) -> Bool = { _ in true }
    @ObservationIgnored private let features: [any IslandModule]
    @ObservationIgnored private let context: ModuleContext

    init(context: ModuleContext, features: [any IslandModule]) {
        self.context = context
        self.features = features
        saved = context.preferences.load(for: Self.widgetsKey) ?? Self.suggested
        opensFirst = context.preferences.load(for: Self.opensFirstKey) ?? true
    }

    var widgets: [HomeWidget] {
        saved.compactMap { widget in
            guard isFeatureOn(widget.id), let sizes = feature(widget.id)?.widgetSizes, let first = sizes.first else {
                return nil
            }
            return sizes.contains(widget.size) ? widget : HomeWidget(id: widget.id, size: first)
        }
    }

    /// Features that are on and could still be added.
    var available: [ModuleDescriptor] {
        let used = Set(widgets.map(\.id))
        return features
            .filter { !$0.widgetSizes.isEmpty && !used.contains($0.descriptor.id) && isFeatureOn($0.descriptor.id) }
            .map(\.descriptor)
    }

    var contentHeight: CGFloat {
        let widgets = widgets
        if widgets.isEmpty, !isEditing { return IslandMetrics.promptHeight }
        let grid = max(WidgetPacking(widgets.map(\.size)).height, WidgetSize.cell.height)
        return isEditing ? grid + IslandMetrics.spacing + Self.shelfHeight : grid
    }

    func makeContentView() -> AnyView { AnyView(HomeView(home: self)) }

    func makeSettingsView() -> AnyView? { AnyView(HomeSettingsView(home: self)) }

    func feature(_ id: String) -> (any IslandModule)? {
        features.first { $0.descriptor.id == id }
    }

    func open(_ id: String) {
        context.island.selectedModuleID = id
    }

    // MARK: Editing

    func startEditing() {
        context.island.expand(moduleID: Self.id)
        context.island.setPinned(true, by: Self.editPin)
        isEditing = true
    }

    func stopEditing() {
        isEditing = false
        context.island.setPinned(false, by: Self.editPin)
    }

    /// The view of one opening may leave after the next one has appeared.
    func viewDisappeared() {
        if !context.island.isExpanded || context.island.selectedModuleID != Self.id { stopEditing() }
    }

    func add(_ id: String) {
        guard !widgets.contains(where: { $0.id == id }), let size = feature(id)?.widgetSizes.first else { return }
        saved = saved.filter { $0.id != id } + [HomeWidget(id: id, size: size)]
    }

    func remove(_ id: String) {
        saved.removeAll { $0.id == id }
    }

    func resize(_ id: String, to size: WidgetSize) {
        guard let index = saved.firstIndex(where: { $0.id == id }) else { return }
        saved[index].size = size
    }

    /// Goes through the sizes of the widget, from the smallest to the largest and back.
    func resize(_ widget: HomeWidget) {
        let sizes = sizes(of: widget.id)
        guard let index = sizes.firstIndex(of: widget.size) else { return }
        resize(widget.id, to: sizes[(index + 1) % sizes.count])
    }

    func sizes(of id: String) -> [WidgetSize] {
        let supported = feature(id)?.widgetSizes ?? []
        return WidgetSize.allCases.filter(supported.contains)
    }

    /// Moves a widget to the position currently held by another.
    func move(_ id: String, to destination: String) {
        guard id != destination, let source = saved.firstIndex(where: { $0.id == id }),
              let target = saved.firstIndex(where: { $0.id == destination }) else { return }
        saved.insert(saved.remove(at: source), at: target)
    }

    func move(_ id: String, by offset: Int) {
        let visible = widgets
        guard let index = visible.firstIndex(where: { $0.id == id }), visible.indices.contains(index + offset) else {
            return
        }
        move(id, to: visible[index + offset].id)
    }

    func restoreSuggested() {
        saved = Self.suggested
    }
}
