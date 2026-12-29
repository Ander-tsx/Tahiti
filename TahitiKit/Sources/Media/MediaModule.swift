import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class MediaModule: IslandModule {
    public let descriptor = ModuleDescriptor(
        id: "media",
        title: String(localized: "Now Playing"),
        symbolName: "play.circle.fill"
    )
    @ObservationIgnored private let context: ModuleContext

    public init(context: ModuleContext) {
        self.context = context
    }

    public func makeContentView() -> AnyView {
        AnyView(IslandEmptyState(symbolName: descriptor.symbolName, title: "Now Playing", message: "Coming soon"))
    }
}
