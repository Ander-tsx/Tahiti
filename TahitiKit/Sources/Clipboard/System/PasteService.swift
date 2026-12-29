import AppKit
import ApplicationServices
import Carbon.HIToolbox
import TahitiUI

@MainActor
protocol PasteService {
    var isAllowed: Bool { get }
    func requestAccess()
    /// Sends Command-V to the frontmost app.
    func paste()
}

struct SystemPasteService: PasteService {
    var isAllowed: Bool { AXIsProcessTrusted() }

    func requestAccess() {
        // The literal value of kAXTrustedCheckOptionPrompt, a global that strict concurrency rejects.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    func paste() {
        guard let app = NSWorkspace.shared.frontmostApplication, app != .current else { return }
        let source = CGEventSource(stateID: .privateState)
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: Self.pasteKeyCode, keyDown: isDown)
            event?.flags = .maskCommand
            event?.postToPid(app.processIdentifier)
        }
    }

    /// Finds V in the current layout, since layouts such as Dvorak move it.
    private static var pasteKeyCode: CGKeyCode {
        let code = (0 ..< 50).first { KeyCombo(keyCode: UInt32($0), modifiers: 0).displayString == "V" }
        return CGKeyCode(code ?? kVK_ANSI_V)
    }
}
