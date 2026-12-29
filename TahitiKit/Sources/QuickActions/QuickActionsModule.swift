import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class QuickActionsModule: IslandModule {
    public let descriptor = ModuleDescriptor(
        id: "quick-actions",
        title: String(localized: "Quick Actions"),
        summary: String(localized: "Apps, files, websites, shortcuts and commands in one click."),
        symbolName: "bolt.fill"
    )
    @ObservationIgnored let store: QuickActionsStore

    public convenience init(context: ModuleContext) {
        self.init(context: context, system: LiveActionSystem(), shortcuts: context.hotKeys)
    }

    init(context: ModuleContext, system: any ActionSystem, shortcuts: any ShortcutRegistering) {
        store = QuickActionsStore(context: context, moduleID: descriptor.id, system: system, shortcuts: shortcuts)
    }

    public func activate() {
        store.activate()
    }

    public func deactivate() {
        store.deactivate()
    }

    public var contentHeight: CGFloat {
        if store.confirmation != nil || store.actions.isEmpty { return IslandMetrics.promptHeight }
        return QuickActionsGridView.height(count: store.actions.count)
    }

    public var widgetSizes: [WidgetSize] { [.medium, .small, .tall, .large] }

    public func makeWidget(_ size: WidgetSize) -> AnyView {
        store.load()
        return AnyView(QuickActionsWidget(store: store, size: size))
    }

    public func makeContentView() -> AnyView {
        store.load()
        return AnyView(QuickActionsGridView(store: store))
    }

    public func makeSettingsView() -> AnyView? {
        store.load()
        return AnyView(QuickActionsSettingsView(store: store))
    }
}
