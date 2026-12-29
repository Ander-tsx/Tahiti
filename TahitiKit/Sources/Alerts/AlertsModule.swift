import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class AlertsModule: IslandModule {
    static let settingsKey = "alerts.settings"
    static let historyKey = "alerts.history"
    static let historyLimit = 20

    public let descriptor = ModuleDescriptor(
        id: "alerts",
        title: String(localized: "Alerts"),
        summary: String(localized: "Brief notices for power, sound and network changes."),
        symbolName: "bell.fill"
    )

    let status: StatusModel
    private(set) var history: [AlertRecord]
    var settings: AlertsSettings {
        didSet {
            guard settings != oldValue else { return }
            context.preferences.save(settings, for: Self.settingsKey)
            status.apply(settings)
        }
    }

    @ObservationIgnored private let context: ModuleContext

    public convenience init(context: ModuleContext) {
        self.init(context: context, sources: .live(), delays: SettleDelays())
    }

    init(context: ModuleContext, sources: StatusSources, delays: SettleDelays) {
        self.context = context
        let settings = context.preferences.load(AlertsSettings.self, for: Self.settingsKey) ?? AlertsSettings()
        self.settings = settings
        history = context.preferences.load([AlertRecord].self, for: Self.historyKey) ?? []
        status = StatusModel(settings: settings, sources: sources, delays: delays)
    }

    public func activate() {
        status.onEvent = { [weak self] in self?.show($0) }
        status.activate()
    }

    public func deactivate() {
        status.deactivate()
    }

    public var contentHeight: CGFloat {
        min(max(IslandMetrics.contentSize.height, 37 + 35 * CGFloat(history.count)), 226)
    }

    public var widgetSizes: [WidgetSize] { [.small, .medium, .large] }

    public func makeWidget(_ size: WidgetSize) -> AnyView {
        AnyView(AlertsWidget(module: self, size: size))
    }

    public func makeContentView() -> AnyView {
        AnyView(AlertsContentView(module: self))
    }

    public func makeSettingsView() -> AnyView? {
        AnyView(AlertsSettingsView(module: self))
    }

    func clearHistory() {
        history = []
        context.preferences.save(history, for: Self.historyKey)
    }

    /// With the island open, the output was most likely just chosen there.
    private func isAlreadyVisible(_ event: AlertEvent) -> Bool {
        if case .outputChanged = event { context.island.isExpanded } else { false }
    }

    private func show(_ event: AlertEvent) {
        if !isAlreadyVisible(event) { context.notices.post(event.notice) }
        history = Array(([event.record(at: Date())] + history).prefix(Self.historyLimit))
        context.preferences.save(history, for: Self.historyKey)
    }
}
