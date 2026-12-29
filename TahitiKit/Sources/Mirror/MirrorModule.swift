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
        summary: String(localized: "A quick look at yourself before a call."),
        symbolName: "web.camera.fill"
    )
    @ObservationIgnored private let controller: MirrorController

    public convenience init(context: ModuleContext) {
        self.init(controller: MirrorController(context: context))
    }

    init(controller: MirrorController) {
        self.controller = controller
    }

    public func activate() { controller.activate() }

    public func deactivate() { controller.deactivate() }

    public var contentHeight: CGFloat {
        controller.isAuthorized ? IslandMetrics.contentSize.height : IslandMetrics.promptHeight
    }

    public var widgetSizes: [WidgetSize] { [.small, .tall, .large, .medium] }

    public func makeWidget(_: WidgetSize) -> AnyView {
        AnyView(MirrorWidget(controller: controller))
    }

    public func makeContentView() -> AnyView { AnyView(MirrorView(controller: controller)) }
}
