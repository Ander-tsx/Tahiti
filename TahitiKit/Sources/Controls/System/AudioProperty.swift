import CoreAudio

/// Typed access to one Core Audio property.
struct AudioProperty {
    let object: AudioObjectID
    private(set) var address: AudioObjectPropertyAddress

    init(
        _ object: AudioObjectID,
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) {
        self.object = object
        address = AudioObjectPropertyAddress(
            mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain
        )
    }

    var isSettable: Bool {
        var address = address
        var settable: DarwinBoolean = false
        guard AudioObjectHasProperty(object, &address) else { return false }
        return AudioObjectIsPropertySettable(object, &address, &settable) == noErr && settable.boolValue
    }

    func read<Value: BitwiseCopyable>(default value: Value) -> Value? {
        var address = address
        var result = value
        var size = UInt32(MemoryLayout<Value>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &result) == noErr else { return nil }
        return result
    }

    func write(_ value: some BitwiseCopyable) {
        var address = address
        var value = value
        AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(MemoryLayout.size(ofValue: value)), &value)
    }

    func readString() -> String? {
        var address = address
        var result: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &result) == noErr else { return nil }
        return result?.takeRetainedValue() as String?
    }

    func readObjects() -> [AudioObjectID] {
        var address = address
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return Array(ids.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }

    /// Changes arrive through `HardwareSignal.audio`. Listener blocks cannot be used from Swift: Core Audio removes
    /// them
    /// by identity, but each call wraps the closure in a new block, so they would stay registered for ever.
    func addListener() {
        var address = address
        AudioObjectAddPropertyListener(object, &address, Self.sendSignal, nil)
    }

    func removeListener() {
        var address = address
        AudioObjectRemovePropertyListener(object, &address, Self.sendSignal, nil)
    }

    private static let sendSignal: AudioObjectPropertyListenerProc = { _, _, _, _ in
        HardwareSignal.audio.send()
        return noErr
    }
}
