import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class AgendaModule: IslandModule {
    public let descriptor = ModuleDescriptor(
        id: "agenda",
        title: String(localized: "Agenda"),
        summary: String(localized: "Your events, reminders and video calls."),
        symbolName: "calendar"
    )
    @ObservationIgnored private let controller: AgendaController

    public convenience init(context: ModuleContext) {
        self.init(controller: AgendaController(context: context))
    }

    init(controller: AgendaController) {
        self.controller = controller
    }

    public var liveActivity: LiveActivity? {
        guard controller.settings.showsCountdown, let event = controller.highlighted else { return nil }
        return LiveActivity(priority: controller.hasHighlightedBegun ? .ongoing : .timeSensitive) {
            AgendaActivityIcon(event: event)
        } trailing: {
            AgendaActivityCountdown(event: event, locale: controller.locale)
        }
    }

    public func activate() { controller.activate() }

    public func deactivate() { controller.deactivate() }

    public func makeContentView() -> AnyView { AnyView(AgendaView(controller: controller)) }

    public func makeSettingsView() -> AnyView? { AnyView(AgendaSettingsView(controller: controller)) }
}
