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
    @ObservationIgnored private let context: ModuleContext

    public init(context: ModuleContext) {
        self.context = context
    }

    public func makeContentView() -> AnyView {
        AnyView(IslandEmptyState(symbolName: descriptor.symbolName, title: "Quick Actions", message: "Coming soon"))
    }
}
