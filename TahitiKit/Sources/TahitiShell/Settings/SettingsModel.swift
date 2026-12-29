import Observation

enum SettingsPage: Hashable {
    case general, appearance, modules, about
    case module(String)
}

@MainActor
@Observable
final class SettingsModel {
    var page: SettingsPage? = .general
    /// False when another app or the system already owns the chosen shortcut.
    var isShortcutAvailable = true
    let registry: ModuleRegistry
    let preferences: ShellPreferences
    let loginItem: LoginItem
    let updater: any AppUpdater
    /// Opens the welcome guide again. Set by the shell.
    @ObservationIgnored var showWelcome: @MainActor () -> Void = {}

    var title: String {
        switch page ?? .general {
        case .general: String(localized: "General")
        case .appearance: String(localized: "Appearance")
        case .modules: String(localized: "Features")
        case .about: String(localized: "About")
        case let .module(id): registry.module(id: id)?.descriptor.title ?? ""
        }
    }

    init(registry: ModuleRegistry, preferences: ShellPreferences, loginItem: LoginItem, updater: any AppUpdater) {
        self.registry = registry
        self.preferences = preferences
        self.loginItem = loginItem
        self.updater = updater
    }
}
