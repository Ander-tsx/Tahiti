import AppKit
import Carbon.HIToolbox
import TahitiUI

@MainActor
extension KeyCombo {
    /// The shortcut as a menu shows it, or nil for keys without a plain character, such as F5.
    var menuEquivalent: (key: String, modifiers: NSEvent.ModifierFlags)? {
        let mask = Int(modifiers)
        var flags: NSEvent.ModifierFlags = []
        if mask & controlKey != 0 { flags.insert(.control) }
        if mask & optionKey != 0 { flags.insert(.option) }
        if mask & shiftKey != 0 { flags.insert(.shift) }
        if mask & cmdKey != 0 { flags.insert(.command) }
        if Int(keyCode) == kVK_Space { return (" ", flags) }
        let name = displayString.drop { "⌃⌥⇧⌘".contains($0) }
        guard name.count == 1, let character = name.first, character.isLetter || character.isNumber else { return nil }
        return (name.lowercased(), flags)
    }
}
