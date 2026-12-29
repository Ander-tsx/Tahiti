import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class FocusModule: IslandModule {
    public let descriptor = ModuleDescriptor(
        id: "focus",
        title: String(localized: "Focus"),
        summary: String(localized: "A Pomodoro timer with breaks and a daily total."),
        symbolName: "timer"
    )
    @ObservationIgnored private let controller: FocusController

    public convenience init(context: ModuleContext) {
        self.init(controller: FocusController(context: context))
    }

    init(controller: FocusController) {
        self.controller = controller
    }

    public var liveActivity: LiveActivity? {
        guard !controller.timer.isIdle else { return nil }
        return LiveActivity(priority: controller.timer.endDate == nil ? .ambient : .timeSensitive) {
            FocusActivityRing(controller: controller)
        } trailing: {
            FocusActivityTime(controller: controller)
        }
    }

    public func activate() { controller.activate() }

    public func deactivate() { controller.deactivate() }

    public var widgetSizes: [WidgetSize] { [.small, .medium, .tall] }

    public func makeWidget(_ size: WidgetSize) -> AnyView {
        AnyView(FocusWidget(controller: controller, size: size))
    }

    public func makeContentView() -> AnyView { AnyView(FocusView(controller: controller)) }

    public func makeSettingsView() -> AnyView? { AnyView(FocusSettingsView(controller: controller)) }
}
