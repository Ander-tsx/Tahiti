import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class ClipboardModule: IslandModule {
    public let descriptor = ModuleDescriptor(
        id: "clipboard",
        title: String(localized: "Clipboard"),
        symbolName: "list.clipboard.fill"
    )
    @ObservationIgnored private let context: ModuleContext

    public init(context: ModuleContext) {
        self.context = context
    }

    public func makeContentView() -> AnyView {
        AnyView(IslandEmptyState(symbolName: descriptor.symbolName, title: "Clipboard", message: "Coming soon"))
    }
}
