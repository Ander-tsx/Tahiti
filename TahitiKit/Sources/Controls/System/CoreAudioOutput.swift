import AudioToolbox
import CoreAudio
import Foundation

final class CoreAudioOutput: AudioOutputControlling {
    private static let system = AudioObjectID(kAudioObjectSystemObject)

    private var observer: (any NSObjectProtocol)?
    private var systemProperties: [AudioProperty] = []
    private var deviceProperties: [AudioProperty] = []

    var devices: [OutputDevice] {
        AudioProperty(Self.system, kAudioHardwarePropertyDevices).readObjects().compactMap { Self.outputDevice($0) }
    }

    var currentDeviceID: UInt32? {
        let id = AudioProperty(Self.system, kAudioHardwarePropertyDefaultOutputDevice).read(default: AudioObjectID(0))
        return id == kAudioObjectUnknown ? nil : id
    }

    var volume: Double? {
        guard let property = volumeProperty, property.isSettable else { return nil }
        return property.read(default: Float32(0)).map(Double.init)
    }

    var isMuted: Bool? {
        guard let property = muteProperty, property.isSettable else { return nil }
        return property.read(default: UInt32(0)).map { $0 != 0 }
    }

    func setVolume(_ volume: Double) {
        volumeProperty?.write(Float32(volume))
    }

    func setMuted(_ isMuted: Bool) {
        muteProperty?.write(UInt32(isMuted ? 1 : 0))
    }

    func select(_ id: UInt32) {
        AudioProperty(Self.system, kAudioHardwarePropertyDefaultOutputDevice).write(id)
    }

    func start(onChange: @escaping @MainActor () -> Void) {
        stop()
        observer = HardwareSignal.audio.observe { [weak self] in
            self?.observeCurrentDevice()
            onChange()
        }
        systemProperties = [
            AudioProperty(Self.system, kAudioHardwarePropertyDefaultOutputDevice),
            AudioProperty(Self.system, kAudioHardwarePropertyDevices),
        ]
        systemProperties.forEach { $0.addListener() }
        observeCurrentDevice()
    }

    func stop() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        (systemProperties + deviceProperties).forEach { $0.removeListener() }
        systemProperties = []
        deviceProperties = []
    }

    private func observeCurrentDevice() {
        guard deviceProperties.first?.object != currentDeviceID else { return }
        deviceProperties.forEach { $0.removeListener() }
        deviceProperties = [volumeProperty, muteProperty].compactMap(\.self)
        deviceProperties.forEach { $0.addListener() }
    }

    private var volumeProperty: AudioProperty? {
        currentDeviceID.map {
            AudioProperty(
                $0, kAudioHardwareServiceDeviceProperty_VirtualMainVolume, scope: kAudioDevicePropertyScopeOutput
            )
        }
    }

    private var muteProperty: AudioProperty? {
        currentDeviceID.map { AudioProperty($0, kAudioDevicePropertyMute, scope: kAudioDevicePropertyScopeOutput) }
    }

    private static func outputDevice(_ id: AudioObjectID) -> OutputDevice? {
        let output = kAudioDevicePropertyScopeOutput
        guard
            AudioProperty(id, kAudioDevicePropertyDeviceCanBeDefaultDevice, scope: output)
                .read(default: UInt32(0)) == 1,
            AudioProperty(id, kAudioDevicePropertyIsHidden).read(default: UInt32(0)) != 1,
            let name = AudioProperty(id, kAudioObjectPropertyName).readString()
        else { return nil }
        let transport = AudioProperty(id, kAudioDevicePropertyTransportType).read(default: UInt32(0)) ?? 0
        let source = AudioProperty(id, kAudioDevicePropertyDataSource, scope: output).read(default: UInt32(0)) ?? 0
        return OutputDevice(
            id: id, name: name, symbolName: OutputSymbol.name(device: name, transport: transport, source: source)
        )
    }
}
