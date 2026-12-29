import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class ControlsModule: IslandModule {
    public let descriptor = ModuleDescriptor(
        id: "controls",
        title: String(localized: "Controls"),
        symbolName: "slider.horizontal.3"
    )
    @ObservationIgnored private let context: ModuleContext

    public init(context: ModuleContext) {
        self.context = context
    }

    public func makeContentView() -> AnyView {
        AnyView(IslandEmptyState(symbolName: descriptor.symbolName, title: "Controls", message: "Coming soon"))
    }
}
