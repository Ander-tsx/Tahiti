import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class NotesModule: IslandModule {
    public let descriptor = ModuleDescriptor(
        id: NotesController.moduleID,
        title: String(localized: "Notes"),
        summary: String(localized: "Write down an idea or a checklist without leaving what you are doing."),
        symbolName: "note.text"
    )
    @ObservationIgnored private let controller: NotesController

    public convenience init(context: ModuleContext) {
        self.init(controller: NotesController(context: context))
    }

    init(controller: NotesController) {
        self.controller = controller
    }

    public func activate() { controller.activate() }

    public func deactivate() { controller.deactivate() }

    public var contentHeight: CGFloat {
        controller.contentHeight
    }

    public var widgetSizes: [WidgetSize] { [.medium, .small, .tall, .large] }

    public func makeWidget(_ size: WidgetSize) -> AnyView {
        AnyView(NotesWidget(controller: controller, size: size))
    }

    public func makeContentView() -> AnyView { AnyView(NotesView(controller: controller)) }

    public func makeSettingsView() -> AnyView? { AnyView(NotesSettingsView(controller: controller)) }
}
