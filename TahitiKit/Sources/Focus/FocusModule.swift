import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class FocusModule: IslandModule {
    public let descriptor = ModuleDescriptor(id: "focus", title: String(localized: "Focus"), symbolName: "timer")
    @ObservationIgnored private let context: ModuleContext

    public init(context: ModuleContext) {
        self.context = context
    }

    public func makeContentView() -> AnyView {
        AnyView(IslandEmptyState(symbolName: descriptor.symbolName, title: "Focus", message: "Coming soon"))
    }
}
