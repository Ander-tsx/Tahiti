import SwiftUI
import TahitiCore

/// A feature hosted by the island. Conforming types should be `@Observable` so the shell reacts to `liveActivity`.
@MainActor
public protocol IslandModule: AnyObject {
    var descriptor: ModuleDescriptor { get }
    /// Content for the closed island, or nil when there is nothing worth showing.
    var liveActivity: LiveActivity? { get }
    /// Height that shows the current content. The shell keeps it within `IslandMetrics.contentHeights`.
    var contentHeight: CGFloat { get }
    /// Shapes of the Home widget, the suggested one first. Empty when the feature has none.
    var widgetSizes: [WidgetSize] { get }

    /// Called when the module is enabled. Start observers here, never in `init`.
    func activate()
    /// Called when the module is disabled and before the app quits. Must release every system resource.
    func deactivate()
    /// Fills the width of `IslandMetrics.contentSize` and `contentHeight`. Created when the tab becomes visible.
    func makeContentView() -> AnyView
    /// Fills the area of one of `widgetSizes`. The shell adds the card behind it.
    func makeWidget(_ size: WidgetSize) -> AnyView
    func makeSettingsView() -> AnyView?
}

public extension IslandModule {
    var liveActivity: LiveActivity? { nil }
    var contentHeight: CGFloat { IslandMetrics.contentSize.height }
    var widgetSizes: [WidgetSize] { [] }

    func makeWidget(_: WidgetSize) -> AnyView { AnyView(EmptyView()) }
    func activate() {}
    func deactivate() {}
    func makeSettingsView() -> AnyView? { nil }
}

/// A feature that takes files dropped anywhere on the island.
@MainActor
public protocol FileReceiver: IslandModule {
    /// Whether dragging files onto a closed island opens this module.
    var opensForFiles: Bool { get }

    func receive(_ files: [URL])
}

/// Small views placed on each side of the closed island. Each must fit `IslandMetrics.activitySlotSize`.
@MainActor
public struct LiveActivity {
    public enum Priority: Int, Comparable, Sendable {
        case ambient, ongoing, timeSensitive

        public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    public let priority: Priority
    public let leading: AnyView
    public let trailing: AnyView
    /// A line of text under both sides, for example the lyrics being sung.
    public let caption: String?

    public init(
        priority: Priority, caption: String? = nil, @ViewBuilder leading: () -> some View,
        @ViewBuilder trailing: () -> some View
    ) {
        self.priority = priority
        self.caption = caption
        self.leading = AnyView(leading())
        self.trailing = AnyView(trailing())
    }
}
