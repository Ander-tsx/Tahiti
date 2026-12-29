import AppKit
import Carbon.HIToolbox

public struct KeyCombo: Codable, Hashable, Sendable {
    public let keyCode: UInt32
    /// Carbon modifier mask.
    public let modifiers: UInt32

    public init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// Returns nil unless the event includes Command, Control or Option, or is a function key.
    public init?(event: NSEvent) {
        let flags = event.modifierFlags
        var mask = 0
        if flags.contains(.command) { mask |= cmdKey }
        if flags.contains(.option) { mask |= optionKey }
        if flags.contains(.control) { mask |= controlKey }
        let isFunctionKey = Self.functionKeys[Int(event.keyCode)] != nil
        guard mask != 0 || isFunctionKey else { return nil }
        if flags.contains(.shift) { mask |= shiftKey }
        self.init(keyCode: UInt32(event.keyCode), modifiers: UInt32(mask))
    }

    @MainActor public var displayString: String {
        let mask = Int(modifiers)
        var text = ""
        if mask & controlKey != 0 { text += "⌃" }
        if mask & optionKey != 0 { text += "⌥" }
        if mask & shiftKey != 0 { text += "⇧" }
        if mask & cmdKey != 0 { text += "⌘" }
        return text + keyName
    }

    @MainActor private var keyName: String {
        let code = Int(keyCode)
        return Self.functionKeys[code] ?? Self.specialKeys[code] ?? layoutCharacter ?? String(localized: "Key \(code)")
    }

    @MainActor private var layoutCharacter: String? {
        guard
            let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
            let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        var deadKeys: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes { buffer -> OSStatus in
            guard let layout = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return -1 }
            return UCKeyTranslate(
                layout, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeys, characters.count, &length, &characters
            )
        }
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: characters, count: length).uppercased()
    }

    private static let functionKeys: [Int: String] = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
    ]

    private static let specialKeys: [Int: String] = [
        kVK_Space: String(localized: "Space"),
        kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
    ]
}
