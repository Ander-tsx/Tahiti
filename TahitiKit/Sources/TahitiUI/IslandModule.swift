import SwiftUI
import TahitiCore

/// A feature hosted by the island. Conforming types should be `@Observable` so the shell reacts to `liveActivity`.
@MainActor
public protocol IslandModule: AnyObject {
    var descriptor: ModuleDescriptor { get }
    /// Content for the closed island, or nil when there is nothing worth showing.
    var liveActivity: LiveActivity? { get }

    /// Called when the module is enabled. Start observers here, never in `init`.
    func activate()
    /// Called when the module is disabled and before the app quits. Must release every system resource.
    func deactivate()
    /// Fills `IslandMetrics.contentSize`. Created when the tab becomes visible.
    func makeContentView() -> AnyView
    func makeSettingsView() -> AnyView?
}

public extension IslandModule {
    var liveActivity: LiveActivity? { nil }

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
