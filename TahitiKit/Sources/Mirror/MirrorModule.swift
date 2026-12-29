import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class MirrorModule: IslandModule {
    public let descriptor = ModuleDescriptor(
        id: "mirror",
        title: String(localized: "Mirror"),
        symbolName: "web.camera.fill"
    )
    @ObservationIgnored private let context: ModuleContext

    public init(context: ModuleContext) {
        self.context = context
    }

    public func makeContentView() -> AnyView {
        AnyView(IslandEmptyState(symbolName: descriptor.symbolName, title: "Mirror", message: "Coming soon"))
    }
}
