import AppKit
import Carbon.HIToolbox
@testable import TahitiUI
import XCTest

@MainActor
final class HotKeyTests: XCTestCase {
    /// Registered for a moment, so it must be one nobody uses.
    private let combo = KeyCombo(
        keyCode: UInt32(kVK_F12),
        modifiers: UInt32(cmdKey | optionKey | controlKey | shiftKey)
    )

    private func isFree(_ combo: KeyCombo) -> Bool {
        let probe = HotKeyCenter()
        defer { probe.unregister(id: "probe") }
        return probe.register(combo, id: "probe") {}
    }

    private func key(_ code: Int, _ modifiers: NSEvent.ModifierFlags = []) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0, context: nil,
            characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: UInt16(code)
        ))
    }

    func testConflictsWithinTheAppAreReported() {
        let center = HotKeyCenter()
        defer { center.unregister(id: "a") }
        XCTAssertTrue(center.register(combo, id: "a") {})
        XCTAssertFalse(center.register(combo, id: "b") {})
        XCTAssertTrue(center.register(combo, id: "a") {})
    }

    func testSuspendingFreesShortcutsUntilResumed() {
        let center = HotKeyCenter()
        defer { center.unregister(id: "a") }
        center.register(combo, id: "a") {}
        XCTAssertFalse(isFree(combo))
        center.suspend()
        XCTAssertTrue(isFree(combo))
        XCTAssertFalse(center.register(combo, id: "b") {})
        center.resume()
        XCTAssertFalse(isFree(combo))
    }

    func testRecordingSuspendsAndResumesBeforeReporting() throws {
        let center = HotKeyCenter()
        defer { center.unregister(id: "a") }
        center.register(combo, id: "a") {}
        let recording = HotKeyRecording()
        var recorded: [KeyCombo?] = []
        recording.start(suspending: center) { [self] in
            recorded.append($0)
            XCTAssertFalse(isFree(combo))
        }
        XCTAssertTrue(isFree(combo))
        try recording.handle(key(kVK_F12, [.command, .option, .control, .shift]))
        XCTAssertEqual(recorded, [combo])
        XCTAssertFalse(recording.isActive)
    }

    func testRecordingEndsWhenFocusMovesOrAnotherStarts() {
        let center = HotKeyCenter()
        let first = HotKeyRecording()
        let second = HotKeyRecording()
        first.start(suspending: center) { _ in XCTFail("Nothing was typed") }
        second.start(suspending: center) { _ in XCTFail("Nothing was typed") }
        XCTAssertFalse(first.isActive)
        XCTAssertTrue(second.isActive)
        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: nil)
        XCTAssertFalse(second.isActive)
    }

    func testSystemShortcutsMatchOnlyWhenEnabled() {
        func entry(_ code: Int, _ modifiers: Int, isEnabled: Bool = true) -> [String: Any] {
            [
                kHISymbolicHotKeyCode: code, kHISymbolicHotKeyModifiers: modifiers,
                kHISymbolicHotKeyEnabled: isEnabled,
            ]
        }
        let space = KeyCombo(keyCode: UInt32(kVK_Space), modifiers: UInt32(controlKey | optionKey))
        XCTAssertTrue(SystemHotKeys.matches(entry(kVK_Space, controlKey | optionKey), space))
        XCTAssertFalse(SystemHotKeys.matches(entry(kVK_Space, controlKey | optionKey, isEnabled: false), space))
        XCTAssertFalse(SystemHotKeys.matches(entry(kVK_Space, controlKey), space))

        let functionFlag = 0x20000
        let missionControl = KeyCombo(keyCode: UInt32(kVK_UpArrow), modifiers: UInt32(controlKey))
        XCTAssertTrue(SystemHotKeys.matches(entry(kVK_UpArrow, controlKey | functionFlag), missionControl))
        let letter = KeyCombo(keyCode: UInt32(kVK_ANSI_F), modifiers: UInt32(controlKey))
        XCTAssertFalse(SystemHotKeys.matches(entry(kVK_ANSI_F, controlKey | functionFlag), letter))
    }
}
