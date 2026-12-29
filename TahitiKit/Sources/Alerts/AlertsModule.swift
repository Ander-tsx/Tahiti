import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class AlertsModule: IslandModule {
    public let descriptor = ModuleDescriptor(id: "alerts", title: String(localized: "Alerts"), symbolName: "bell.fill")
    @ObservationIgnored private let context: ModuleContext

    public init(context: ModuleContext) {
        self.context = context
    }

    public func makeContentView() -> AnyView {
        AnyView(IslandEmptyState(symbolName: descriptor.symbolName, title: "Alerts", message: "Coming soon"))
    }
}
