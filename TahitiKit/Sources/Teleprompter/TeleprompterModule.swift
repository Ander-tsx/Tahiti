import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class TeleprompterModule: IslandModule {
    public let descriptor = ModuleDescriptor(
        id: TeleprompterController.moduleID,
        title: String(localized: "Teleprompter"),
        summary: String(localized: "Scrolls your script right under the camera while you speak."),
        symbolName: "text.viewfinder"
    )
    @ObservationIgnored private let controller: TeleprompterController

    public convenience init(context: ModuleContext) {
        self.init(controller: TeleprompterController(context: context))
    }

    init(controller: TeleprompterController) {
        self.controller = controller
    }

    public func activate() { controller.activate() }

    public func deactivate() { controller.deactivate() }

    public var contentHeight: CGFloat {
        controller.contentHeight
    }

    public var widgetSizes: [WidgetSize] { [.medium, .small] }

    public func makeWidget(_ size: WidgetSize) -> AnyView {
        AnyView(TeleprompterWidget(controller: controller, size: size))
    }

    public func makeContentView() -> AnyView { AnyView(TeleprompterView(controller: controller)) }

    public func makeSettingsView() -> AnyView? { AnyView(TeleprompterSettingsView(controller: controller)) }
}
