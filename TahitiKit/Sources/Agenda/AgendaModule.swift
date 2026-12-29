import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class AgendaModule: IslandModule {
    public let descriptor = ModuleDescriptor(id: "agenda", title: String(localized: "Agenda"), symbolName: "calendar")
    @ObservationIgnored private let context: ModuleContext

    public init(context: ModuleContext) {
        self.context = context
    }

    public func makeContentView() -> AnyView {
        AnyView(IslandEmptyState(symbolName: descriptor.symbolName, title: "Agenda", message: "Coming soon"))
    }
}
