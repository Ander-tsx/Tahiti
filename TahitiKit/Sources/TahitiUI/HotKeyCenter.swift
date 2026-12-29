import Carbon.HIToolbox

/// System-wide keyboard shortcuts. Requires no permissions.
@MainActor
public final class HotKeyCenter {
    private struct Registration {
        let number: UInt32
        let reference: EventHotKeyRef
        let action: @MainActor () -> Void
    }

    private static let signature: OSType = 0x5441_4849
    private var registrations: [String: Registration] = [:]
    private var nextNumber: UInt32 = 1
    private var handler: EventHandlerRef?

    public init() {}

    /// Replaces any shortcut registered under `id`. Returns false when the combination is unavailable.
    @discardableResult
    public func register(_ combo: KeyCombo, id: String, action: @escaping @MainActor () -> Void) -> Bool {
        unregister(id: id)
        installHandlerIfNeeded()
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: nextNumber)
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            combo.keyCode, combo.modifiers, hotKeyID, GetApplicationEventTarget(), 0, &reference
        )
        guard status == noErr, let reference else { return false }
        registrations[id] = Registration(number: nextNumber, reference: reference, action: action)
        nextNumber += 1
        return true
    }

    public func unregister(id: String) {
        guard let registration = registrations.removeValue(forKey: id) else { return }
        UnregisterEventHotKey(registration.reference)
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
