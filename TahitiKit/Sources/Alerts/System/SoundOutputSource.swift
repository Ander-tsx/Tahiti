import CoreAudio
import Foundation

final class SoundOutputSource: StatusSource {
    private nonisolated static let headphoneSource: UInt32 = 0x6864_706E

    private nonisolated static let didChange = Notification.Name("TahitiAlertsOutputDidChange")

    /// Listener blocks cannot be used from Swift: Core Audio removes them by identity, but each call wraps the closure
    /// in a new block. The callback runs on Core Audio's thread, which posting directly would block.
    private nonisolated static let listener: AudioObjectPropertyListenerProc = { _, _, _, _ in
        DispatchQueue.main.async { NotificationCenter.default.post(name: SoundOutputSource.didChange, object: nil) }
        return noErr
    }

    private var observer: (any NSObjectProtocol)?

    var current: SoundOutput? {
        var device = AudioObjectID(kAudioObjectUnknown)
        guard
            Self.read(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, &device),
            device != kAudioObjectUnknown,
            let name = Self.string(device, kAudioObjectPropertyName)
        else { return nil }
        var transport: UInt32 = 0
        var source: UInt32 = 0
        _ = Self.read(device, kAudioDevicePropertyTransportType, &transport)
        _ = Self.read(device, kAudioDevicePropertyDataSource, scope: kAudioDevicePropertyScopeOutput, &source)
        return SoundOutput(
            id: Self.string(device, kAudioDevicePropertyDeviceUID) ?? name,
            name: name,
            symbolName: Self.symbolName(name: name, transport: transport, source: source)
        )
    }

    func start(onChange: @escaping @MainActor () -> Void) {
        stop()
        observer = NotificationCenter.default.addObserver(forName: Self.didChange, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated(onChange)
        }
        var address = Self.address(kAudioHardwarePropertyDefaultOutputDevice)
        AudioObjectAddPropertyListener(AudioObjectID(kAudioObjectSystemObject), &address, Self.listener, nil)
    }

    func stop() {
        guard let observer else { return }
        NotificationCenter.default.removeObserver(observer)
        self.observer = nil
        var address = Self.address(kAudioHardwarePropertyDefaultOutputDevice)
        AudioObjectRemovePropertyListener(AudioObjectID(kAudioObjectSystemObject), &address, Self.listener, nil)
    }

    nonisolated static func symbolName(name: String, transport: UInt32, source: UInt32) -> String {
        if name.localizedCaseInsensitiveContains("AirPods") { return "airpods" }
        return switch transport {
        case kAudioDeviceTransportTypeBuiltIn: source == headphoneSource ? "headphones" : "speaker.wave.2.fill"
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: "headphones"
        case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort: "display"
        case kAudioDeviceTransportTypeAirPlay: "airplayaudio"
        default: "hifispeaker.fill"
        }
    }

    private static func address(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func read(
        _ object: AudioObjectID,
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
        _ value: inout UInt32
    ) -> Bool {
        var address = address(selector, scope: scope)
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr
    }

    private static func string(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var address = address(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }
}
