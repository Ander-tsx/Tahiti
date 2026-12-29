import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class KeepAwakeModule: IslandModule {
    static let settingsKey = "keep-awake.settings"
    static let shortcutID = "keep-awake.toggle"

    public let descriptor = ModuleDescriptor(
        id: "keep-awake",
        title: String(localized: "Keep Awake"),
        summary: String(localized: "Keeps your Mac from sleeping for as long as you choose."),
        symbolName: "cup.and.saucer.fill"
    )

    let controller: AwakeController
    private(set) var isShortcutUnavailable = false
    var settings: AwakeSettings {
        didSet { settingsChanged(from: oldValue) }
    }

    @ObservationIgnored private let context: ModuleContext
    @ObservationIgnored private var isActive = false

    public convenience init(context: ModuleContext) {
        self.init(context: context, system: .live(), sleepSetting: SleepSettingRunner())
    }

    init(context: ModuleContext, system: AwakeSystem, sleepSetting: any SleepSettingRunning) {
        self.context = context
        let settings = context.preferences.load(AwakeSettings.self, for: Self.settingsKey) ?? AwakeSettings()
        self.settings = settings
        controller = AwakeController(
            settings: settings,
            system: system,
            closedLid: ClosedLidController(preferences: context.preferences, runner: sleepSetting)
        )
    }

    public var liveActivity: LiveActivity? {
        if controller.needsSleepRestored {
            return LiveActivity(priority: .ongoing) {
                ActivitySymbol(name: "exclamationmark.triangle.fill", tint: IslandPalette.warm)
                    .accessibilityLabel("Sleep is still disabled")
            } trailing: {
                ActivitySymbol(name: "laptopcomputer", tint: IslandPalette.warm)
            }
        }
        guard let session = controller.session else { return nil }
        return LiveActivity(priority: .ambient) {
            ActivitySymbol(name: descriptor.symbolName, tint: IslandPalette.accentTint)
                .accessibilityLabel("Keep Awake is on")
        } trailing: {
            SessionActivityDetail(session: session)
        }
    }

    public func activate() {
        guard !isActive else { return }
        isActive = true
        controller.onEvent = { [weak self] in self?.post($0) }
        controller.activate()
        registerShortcut()
    }

    public func deactivate() {
        guard isActive else { return }
        isActive = false
        context.hotKeys.unregister(id: Self.shortcutID)
        controller.deactivate()
    }

    public var widgetSizes: [WidgetSize] { [.small, .medium, .tall] }

    public func makeWidget(_ size: WidgetSize) -> AnyView {
        AnyView(AwakeWidget(controller: controller, size: size))
    }

    public func makeContentView() -> AnyView {
        AnyView(AwakeContentView(module: self))
    }

    public func makeSettingsView() -> AnyView? {
        AnyView(AwakeSettingsView(module: self))
    }

    private func settingsChanged(from old: AwakeSettings) {
        guard settings != old else { return }
        context.preferences.save(settings, for: Self.settingsKey)
        controller.apply(settings)
        if settings.shortcut != old.shortcut, isActive { registerShortcut() }
    }

    private func registerShortcut() {
        context.hotKeys.unregister(id: Self.shortcutID)
        isShortcutUnavailable = false
        guard let shortcut = settings.shortcut else { return }
        isShortcutUnavailable = !context.hotKeys.register(shortcut, id: Self.shortcutID) { [weak self] in
            self?.controller.toggle()
        }
    }

    private func post(_ event: AwakeEvent) {
        guard settings.showsNotices || event.isImportant else { return }
        context.notices.post(event.notice)
    }
}
