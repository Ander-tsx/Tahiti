import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class ConverterModule: FileReceiver {
    public let descriptor = ModuleDescriptor(
        id: ConverterController.moduleID,
        title: String(localized: "Converter"),
        summary: String(localized: "Drop images, documents, audio or video and drag them out in another format."),
        symbolName: "arrow.triangle.2.circlepath"
    )
    @ObservationIgnored private let controller: ConverterController

    public convenience init(context: ModuleContext) {
        self.init(controller: ConverterController(context: context))
    }

    init(controller: ConverterController) {
        self.controller = controller
    }

    public var opensForFiles: Bool { controller.settings.opensForFiles }

    public var liveActivity: LiveActivity? {
        guard case let .converting(progress) = controller.phase else { return nil }
        return LiveActivity(priority: .ongoing) {
            Image(systemName: descriptor.symbolName).foregroundStyle(IslandPalette.accentTint)
        } trailing: {
            Text(progress, format: .percent.precision(.fractionLength(0))).monospacedDigit()
        }
    }

    public func receive(_ files: [URL]) { controller.receive(files) }

    public func activate() { controller.activate() }

    public func deactivate() { controller.deactivate() }

    public var contentHeight: CGFloat {
        controller.contentHeight
    }

    public var widgetSizes: [WidgetSize] { [.small, .medium] }

    public func makeWidget(_: WidgetSize) -> AnyView {
        AnyView(ConverterWidget(controller: controller))
    }

    public func makeContentView() -> AnyView { AnyView(ConverterView(controller: controller)) }

    public func makeSettingsView() -> AnyView? { AnyView(ConverterSettingsView(controller: controller)) }
}
