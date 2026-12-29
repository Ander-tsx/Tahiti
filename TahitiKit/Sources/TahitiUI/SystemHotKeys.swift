import Carbon.HIToolbox

/// The shortcuts turned on in System Settings. Registering one of these succeeds, but macOS handles it first.
public enum SystemHotKeys {
    private static let functionFlag = 0x20000
    /// Function, navigation and arrow keys, which always carry the function flag.
    private static let functionKeyCodes = kVK_F5 ... kVK_UpArrow

    public static func contains(_ combo: KeyCombo) -> Bool {
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr,
              let entries = list?.takeRetainedValue() as? [[String: Any]] else { return false }
        return entries.contains { matches($0, combo) }
    }

    static func matches(_ entry: [String: Any], _ combo: KeyCombo) -> Bool {
        guard entry[kHISymbolicHotKeyEnabled] as? Bool == true,
              let keyCode = entry[kHISymbolicHotKeyCode] as? Int, keyCode == Int(combo.keyCode),
              var modifiers = entry[kHISymbolicHotKeyModifiers] as? Int else { return false }
        if functionKeyCodes.contains(keyCode) { modifiers &= ~functionFlag }
        return modifiers == Int(combo.modifiers)
    }
}
