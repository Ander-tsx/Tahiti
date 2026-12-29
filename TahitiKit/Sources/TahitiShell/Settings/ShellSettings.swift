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
    /// ⌃⌥Space changes the input source on Macs with several keyboard layouts, so there is an alternative.
    static let suggestedShortcuts = [kVK_Space, kVK_ANSI_T].map {
        KeyCombo(keyCode: UInt32($0), modifiers: UInt32(controlKey | optionKey))
    }

    var openTrigger = OpenTrigger.hover
    var hoverDelay = 0.15
    var playsHaptics = true
    var display = DisplayPreference.menuBar
    var hidesInFullScreen = true
    var showsMenuBarIcon = true
    var shortcut: KeyCombo? = suggestedShortcuts.first
}

extension ShellSettings {
    /// Tolerates missing or unknown values so that settings survive upgrades and downgrades.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func value<Value: Decodable>(_ key: CodingKeys, default fallback: Value) -> Value {
            (try? values.decode(Value.self, forKey: key)) ?? fallback
        }
        let defaults = ShellSettings()
        let delay = value(.hoverDelay, default: defaults.hoverDelay)
        self.init(
            openTrigger: value(.openTrigger, default: defaults.openTrigger),
            hoverDelay: min(max(delay, Self.hoverDelayRange.lowerBound), Self.hoverDelayRange.upperBound),
            playsHaptics: value(.playsHaptics, default: defaults.playsHaptics),
            display: value(.display, default: defaults.display),
            hidesInFullScreen: value(.hidesInFullScreen, default: defaults.hidesInFullScreen),
            showsMenuBarIcon: value(.showsMenuBarIcon, default: defaults.showsMenuBarIcon),
            shortcut: try? values.decode(KeyCombo.self, forKey: .shortcut)
        )
    }
}
