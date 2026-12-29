import Observation
import TahitiCore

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

    init(store: PreferencesStore) {
        self.store = store
        settings = store.load(for: Key.settings) ?? ShellSettings()
        hasShownWelcome = store.load(for: Key.welcome) ?? false
    }
}
