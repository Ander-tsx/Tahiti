import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class KeepAwakeModule: IslandModule {
    public let descriptor = ModuleDescriptor(
        id: "keep-awake",
        title: String(localized: "Keep Awake"),
        symbolName: "cup.and.saucer.fill"
    )
    @ObservationIgnored private let context: ModuleContext

    public init(context: ModuleContext) {
        self.context = context
    }

    public func makeContentView() -> AnyView {
        AnyView(IslandEmptyState(symbolName: descriptor.symbolName, title: "Keep Awake", message: "Coming soon"))
    }
}
