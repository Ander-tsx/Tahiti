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

    public func makeContentView() -> AnyView {
        store.load()
        return AnyView(QuickActionsGridView(store: store))
    }

    public func makeSettingsView() -> AnyView? {
        store.load()
        return AnyView(QuickActionsSettingsView(store: store))
    }
}
