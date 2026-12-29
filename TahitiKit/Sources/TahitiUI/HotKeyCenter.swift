import Carbon.HIToolbox
import SwiftUI

/// System-wide keyboard shortcuts. Requires no permissions.
@MainActor
public final class HotKeyCenter {
    private struct Registration {
        let number: UInt32
        let combo: KeyCombo
        let action: @MainActor () -> Void
        /// Nil while suspended.
        var reference: EventHotKeyRef?
    }

    private static let signature: OSType = 0x5441_4849
    private var registrations: [String: Registration] = [:]
    private var nextNumber: UInt32 = 1
    private var handler: EventHandlerRef?
    private var isSuspended = false

    public init() {}

    /// Replaces any shortcut registered under `id`. Returns false when macOS or another part of the app uses it.
    @discardableResult
    public func register(_ combo: KeyCombo, id: String, action: @escaping @MainActor () -> Void) -> Bool {
        unregister(id: id)
        installHandlerIfNeeded()
        let isTaken = registrations.values.contains { $0.combo == combo } || SystemHotKeys.contains(combo)
        guard !isTaken, let reference = claim(combo, number: nextNumber) else { return false }
        registrations[id] = Registration(number: nextNumber, combo: combo, action: action, reference: reference)
        nextNumber += 1
        if isSuspended { release(id) }
        return true
    }

    public func unregister(id: String) {
        release(id)
        registrations[id] = nil
    }

    /// Lets every shortcut through as ordinary typing, so that one already in use can be recorded.
    public func suspend() {
        isSuspended = true
        for id in registrations.keys { release(id) }
    }

    public func resume() {
        isSuspended = false
        for (id, registration) in registrations where registration.reference == nil {
            registrations[id]?.reference = claim(registration.combo, number: registration.number)
        }
    }

    private func claim(_ combo: KeyCombo, number: UInt32) -> EventHotKeyRef? {
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            combo.keyCode, combo.modifiers, EventHotKeyID(signature: Self.signature, id: number),
            GetApplicationEventTarget(), 0, &reference
        )
        return status == noErr ? reference : nil
    }

    private func release(_ id: String) {
        guard let reference = registrations[id]?.reference else { return }
        UnregisterEventHotKey(reference)
        registrations[id]?.reference = nil
    }

    private func installHandlerIfNeeded() {
        guard handler == nil else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, context in
                guard let event, let context else { return OSStatus(eventNotHandledErr) }
                var hotKeyID = EventHotKeyID()
                GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                    MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID
                )
                let number = hotKeyID.id
                let center = Unmanaged<HotKeyCenter>.fromOpaque(context).takeUnretainedValue()
                MainActor.assumeIsolated { center.handle(number) }
                return noErr
            },
            1, &eventType, Unmanaged.passUnretained(self).toOpaque(), &handler
        )
    }

    private func handle(_ number: UInt32) {
        registrations.values.first { $0.number == number }?.action()
    }
}

public extension EnvironmentValues {
    /// Set by the shell on its windows so that recording a shortcut can suspend the registered ones.
    @Entry var hotKeys: HotKeyCenter?
}
