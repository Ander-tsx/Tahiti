import Carbon.HIToolbox
import TahitiUI

enum OpenTrigger: String, Codable, CaseIterable, Sendable {
    case hover, click
}

enum DisplayPreference: String, Codable, CaseIterable, Sendable {
    case menuBar, builtIn, pointer
}

struct ShellSettings: Codable, Equatable, Sendable {
    static let hoverDelayRange = 0.0 ... 1.0
    static let tabLimits = 2 ... 6
    /// ⌃⌥Space changes the input source on Macs with several keyboard layouts, so there is an alternative.
    static let suggestedShortcuts = [kVK_Space, kVK_ANSI_T].map {
        KeyCombo(keyCode: UInt32($0), modifiers: UInt32(controlKey | optionKey))
    }

    var appearance = IslandAppearance()
    /// Tabs shown in the open island, counting Home.
    var tabLimit = 5
    var openTrigger = OpenTrigger.hover
    var hoverDelay = 0.15
    var playsHaptics = true
    var display = DisplayPreference.menuBar
    var hidesInFullScreen = true
    var showsMenuBarIcon = true
    var shortcut: KeyCombo? = suggestedShortcuts.first
}

extension ShellSettings {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = ShellSettings()
        self.init(
            appearance: values.value(.appearance, default: defaults.appearance),
            tabLimit: values.value(.tabLimit, default: defaults.tabLimit, in: Self.tabLimits),
            openTrigger: values.value(.openTrigger, default: defaults.openTrigger),
            hoverDelay: values.value(.hoverDelay, default: defaults.hoverDelay, in: Self.hoverDelayRange),
            playsHaptics: values.value(.playsHaptics, default: defaults.playsHaptics),
            display: values.value(.display, default: defaults.display),
            hidesInFullScreen: values.value(.hidesInFullScreen, default: defaults.hidesInFullScreen),
            showsMenuBarIcon: values.value(.showsMenuBarIcon, default: defaults.showsMenuBarIcon),
            shortcut: try? values.decode(KeyCombo.self, forKey: .shortcut)
        )
    }
}
