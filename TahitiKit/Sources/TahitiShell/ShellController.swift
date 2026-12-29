import AppKit
import TahitiUI

/// Owns the island, the menu bar item, the app windows and the lifecycle of every module.
@MainActor
public final class ShellController {
    private static let shortcutID = "shell.toggle"

    public let context: ModuleContext
    private let registry: ModuleRegistry
    private let preferences: ShellPreferences
    private let settingsModel: SettingsModel
    private let island: IslandController
    private let statusItem: StatusItemController
    private let settingsWindow: SettingsWindowController
    private let welcomeWindow: WelcomeWindowController
    private let menuActions: MenuActions
    private var shortcut: ObservationLoop<KeyCombo?>?

    public init(context: ModuleContext, modules: [any IslandModule]) {
        self.context = context
        registry = ModuleRegistry(modules: modules, store: context.preferences)
        preferences = ShellPreferences(store: context.preferences)
        settingsModel = SettingsModel(
            registry: registry, preferences: preferences, loginItem: LoginItem(service: SystemLoginItemService())
        )
        let settingsWindow = SettingsWindowController(model: settingsModel, hotKeys: context.hotKeys)
        self.settingsWindow = settingsWindow
        welcomeWindow = WelcomeWindowController(model: settingsModel) { context.island.expand() }
        menuActions = MenuActions(island: context.island) { page in
            context.island.collapse()
            settingsWindow.show(page)
        }
        island = IslandController(registry: registry, context: context, preferences: preferences)
        statusItem = StatusItemController(registry: registry, preferences: preferences, actions: menuActions)
        island.model.openSettings = { [menuActions] in menuActions.openSettings(nil) }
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
    }

    public func stop() {
        shortcut?.cancel()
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
