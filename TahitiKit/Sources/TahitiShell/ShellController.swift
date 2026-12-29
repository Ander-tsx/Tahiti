import AppKit
import TahitiUI

/// Owns the island, the menu bar item, the app windows and the lifecycle of every module.
@MainActor
public final class ShellController {
    private static let shortcutID = "shell.toggle"

    public let context: ModuleContext
    private let registry: ModuleRegistry
    private let preferences: ShellPreferences
    private let home: HomeModule
    private let settingsModel: SettingsModel
    private let island: IslandController
    private let statusItem: StatusItemController
    private let settingsWindow: SettingsWindowController
    private let welcomeWindow: WelcomeWindowController
    private let menuActions: MenuActions
    private let updater: any AppUpdater
    private var newVersion: ObservationLoop<String?>?
    private var shortcut: ObservationLoop<KeyCombo?>?

    public init(context: ModuleContext, updater: any AppUpdater, modules: [any IslandModule]) {
        self.context = context
        self.updater = updater
        let home = HomeModule(context: context, features: modules)
        self.home = home
        registry = ModuleRegistry(modules: [home] + modules, store: context.preferences)
        home.isFeatureOn = { [weak registry] in registry?.isEnabled($0) ?? false }
        preferences = ShellPreferences(store: context.preferences)
        settingsModel = SettingsModel(
            registry: registry, preferences: preferences, loginItem: LoginItem(service: SystemLoginItemService()),
            updater: updater
        )
        let settingsWindow = SettingsWindowController(model: settingsModel, hotKeys: context.hotKeys)
        self.settingsWindow = settingsWindow
        welcomeWindow = WelcomeWindowController(model: settingsModel) { context.island.expand() }
        menuActions = MenuActions(island: context.island, updater: updater) { page in
            context.island.collapse()
            settingsWindow.show(page)
        }
        island = IslandController(registry: registry, context: context, preferences: preferences)
        statusItem = StatusItemController(registry: registry, preferences: preferences, actions: menuActions)
        island.model.updater = updater
        island.model.openSettings = { [menuActions] in menuActions.openSettings(nil) }
        context.island.landingModuleID = { [weak home, weak registry] in
            guard let home, home.opensFirst, registry?.isEnabled(HomeModule.id) == true else { return nil }
            return HomeModule.id
        }
        context.island.openSettings = { [weak menuActions] in menuActions?.showModuleSettings($0) }
    }

    public func start() {
        NSApp.mainMenu = MainMenu.make(actions: menuActions)
        registry.start()
        island.start()
        statusItem.start()
        shortcut = ObservationLoop { [preferences] in
            preferences.settings.shortcut
        } apply: { [weak self] in
            self?.registerShortcut($0)
        }
        settingsModel.showWelcome = { [weak welcomeWindow] in welcomeWindow?.show() }
        welcomeWindow.showOnce()
        newVersion = ObservationLoop { [updater] in
            updater.availableVersion
        } apply: { [context] in
            guard let version = $0 else { return }
            context.notices.post(Notice(
                symbolName: "arrow.down.circle.fill", title: String(localized: "Tahiti \(version) is available"),
                detail: String(localized: "Open the island to update"), tint: IslandPalette.accentTint, duration: 6
            ))
        }
        updater.start()
    }

    public func stop() {
        shortcut?.cancel()
        newVersion?.cancel()
        context.hotKeys.unregister(id: Self.shortcutID)
        statusItem.stop()
        island.stop()
        registry.stop()
    }

    /// The way back in for people who hide the menu bar icon.
    public func showSettings() {
        menuActions.openSettings(nil)
    }

    private func registerShortcut(_ combo: KeyCombo?) {
        guard let combo else {
            context.hotKeys.unregister(id: Self.shortcutID)
            settingsModel.isShortcutAvailable = true
            return
        }
        settingsModel.isShortcutAvailable = context.hotKeys.register(combo, id: Self.shortcutID) { [weak self] in
            self?.context.island.toggle()
        }
    }
}
