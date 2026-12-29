import Observation
import SwiftUI
import TahitiCore
import TahitiUI

struct ControlsSettings: Codable, Equatable {
    var showsVolumeNotices = true
    var showsBrightnessNotices = true
}

@MainActor
@Observable
public final class ControlsModule: IslandModule {
    static let settingsKey = "controls.settings"

    public let descriptor = ModuleDescriptor(
        id: "controls",
        title: String(localized: "Controls"),
        summary: String(localized: "Volume, sound output and screen brightness."),
        symbolName: "slider.horizontal.3"
    )

    let model: ControlsModel
    var settings: ControlsSettings {
        didSet { context.preferences.save(settings, for: Self.settingsKey) }
    }

    @ObservationIgnored private let context: ModuleContext
    @ObservationIgnored private var visibleViews: Set<UUID> = []

    public convenience init(context: ModuleContext) {
        self.init(context: context, model: ControlsModel(audio: CoreAudioOutput(), display: BuiltInDisplay()))
    }

    init(context: ModuleContext, model: ControlsModel) {
        self.context = context
        self.model = model
        settings = context.preferences.load(ControlsSettings.self, for: Self.settingsKey) ?? ControlsSettings()
    }

    public func activate() {
        model.onExternalChange = { [weak self] in self?.post($0) }
        model.activate()
    }

    public func deactivate() {
        model.deactivate()
    }

    public var contentHeight: CGFloat {
        if model.devices.isEmpty, model.brightness == nil { return IslandMetrics.messageHeight }
        let sliders: CGFloat = model.brightness == nil ? 92 : IslandMetrics.contentSize.height
        return max(sliders, min(37 + 32 * CGFloat(model.devices.count), 240))
    }

    public var widgetSizes: [WidgetSize] { [.medium, .small, .large] }

    public func makeWidget(_ size: WidgetSize) -> AnyView {
        AnyView(ControlsWidget(model: model, size: size).onVisibilityChange(setVisible))
    }

    public func makeContentView() -> AnyView {
        AnyView(ControlsContentView(model: model).onVisibilityChange(setVisible))
    }

    public func makeSettingsView() -> AnyView? {
        AnyView(ControlsSettingsView(module: self))
    }

    func setVisible(_ id: UUID, _ isVisible: Bool) {
        if isVisible { visibleViews.insert(id) } else { visibleViews.remove(id) }
    }

    private func post(_ change: ControlsChange) {
        // The sliders already show it.
        if context.island.isExpanded, !visibleViews.isEmpty { return }
        switch change {
        case let .volume(level, isMuted):
            guard settings.showsVolumeNotices else { return }
            context.notices.post(Notice(
                symbolName: LevelSymbol.volume(level, isMuted: isMuted),
                title: isMuted ? String(localized: "Muted") : String(localized: "Volume"),
                level: isMuted ? 0 : level,
                duration: 1.5,
                replacementKey: "controls.volume"
            ))
        case let .brightness(level):
            guard settings.showsBrightnessNotices else { return }
            context.notices.post(Notice(
                symbolName: LevelSymbol.brightness(level),
                title: String(localized: "Brightness"),
                level: level,
                duration: 1.5,
                replacementKey: "controls.brightness"
            ))
        }
    }
}

enum LevelSymbol {
    static func volume(_ level: Double, isMuted: Bool) -> String {
        if isMuted { return "speaker.slash.fill" }
        return switch level {
        case ..<0.01: "speaker.fill"
        case ..<0.34: "speaker.wave.1.fill"
        case ..<0.67: "speaker.wave.2.fill"
        default: "speaker.wave.3.fill"
        }
    }

    static func brightness(_ level: Double) -> String {
        level < 0.5 ? "sun.min.fill" : "sun.max.fill"
    }
}
