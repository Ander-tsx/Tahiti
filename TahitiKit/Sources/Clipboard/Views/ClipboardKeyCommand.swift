import AppKit
import Carbon.HIToolbox

enum ClipboardKeyCommand: Equatable {
    case next, previous, delete, cancel
    case use(asPlainText: Bool)
    case useNumber(Int)

    /// Nil leaves the key to the search field, which needs the sideways arrows while its text is being edited.
    init?(event: NSEvent, hasQuery: Bool, hasSelection: Bool) {
        let editsText = hasQuery && !hasSelection
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        switch Int(event.keyCode) {
        case kVK_RightArrow where modifiers.isEmpty && !editsText, kVK_DownArrow where modifiers.isEmpty: self = .next
        case kVK_LeftArrow where modifiers.isEmpty && !editsText, kVK_UpArrow where modifiers.isEmpty: self = .previous
        case kVK_Return where modifiers.isEmpty, kVK_ANSI_KeypadEnter where modifiers.isEmpty:
            self = .use(asPlainText: false)
        case kVK_Return where modifiers == .shift: self = .use(asPlainText: true)
        case kVK_Escape where modifiers.isEmpty: self = .cancel
        // Holding Delete to empty the search field must not go on to delete items.
        case kVK_Delete where !hasQuery && modifiers.isEmpty && !event.isARepeat, kVK_ForwardDelete where !hasQuery:
            self = .delete
        default:
            guard modifiers == .command, let number = event.charactersIgnoringModifiers.flatMap(Int.init),
                  (1 ... 9).contains(number)
            else { return nil }
            self = .useNumber(number)
        }
    }
}
