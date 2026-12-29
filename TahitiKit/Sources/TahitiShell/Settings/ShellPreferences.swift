import Observation
import TahitiCore
import TahitiUI

@MainActor
@Observable
final class ShellPreferences {
    private enum Key {
        static let settings = "shell.settings"
        static let welcome = "shell.hasShownWelcome"
    }

    var settings: ShellSettings {
        didSet {
            if settings != oldValue { store.save(settings, for: Key.settings) }
        }
    }

    var hasShownWelcome: Bool {
        didSet { store.save(hasShownWelcome, for: Key.welcome) }
    }

    @ObservationIgnored private let store: PreferencesStore

    init(store: PreferencesStore, isReserved: (KeyCombo) -> Bool = SystemHotKeys.contains) {
        self.store = store
        hasShownWelcome = store.load(for: Key.welcome) ?? false
        if let saved = store.load(ShellSettings.self, for: Key.settings) {
            settings = saved
        } else {
            settings = ShellSettings(shortcut: ShellSettings.suggestedShortcuts.first { !isReserved($0) })
            // Saved at once so that later changes in System Settings don't move the user's shortcut.
            store.save(settings, for: Key.settings)
        }
    }
}
