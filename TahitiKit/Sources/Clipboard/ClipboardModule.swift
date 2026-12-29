import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class ClipboardModule: IslandModule {
    public let descriptor = ModuleDescriptor(
        id: "clipboard",
        title: String(localized: "Clipboard"),
        summary: String(localized: "Everything you copied, ready to search and reuse."),
        symbolName: "list.clipboard.fill"
    )
    @ObservationIgnored let store: ClipboardStore
    @ObservationIgnored let artwork: ClipboardArtwork

    public convenience init(context: ModuleContext) {
        self.init(context: context, dependencies: .init(shortcuts: context.hotKeys))
    }

    init(context: ModuleContext, dependencies: ClipboardStore.Dependencies) {
        store = ClipboardStore(context: context, moduleID: descriptor.id, dependencies: dependencies)
        artwork = ClipboardArtwork(storage: store.storage)
    }

    public func activate() {
        store.activate()
    }

    public func deactivate() {
        store.deactivate()
        artwork.removeAll()
    }

    public var contentHeight: CGFloat {
        if !store.items.isEmpty { return IslandMetrics.contentSize.height }
        return store.isAccessDenied ? 200 : 150
    }

    public var widgetSizes: [WidgetSize] { [.medium, .small, .tall, .large] }

    public func makeWidget(_ size: WidgetSize) -> AnyView {
        AnyView(ClipboardWidget(store: store, artwork: artwork, size: size))
    }

    public func makeContentView() -> AnyView {
        AnyView(ClipboardTrayView(store: store, artwork: artwork))
    }

    public func makeSettingsView() -> AnyView? {
        AnyView(ClipboardSettingsView(store: store))
    }
}
