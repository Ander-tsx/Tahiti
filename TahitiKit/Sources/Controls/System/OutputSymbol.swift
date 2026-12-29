import CoreAudio

enum OutputSymbol {
    static let headphoneSource: UInt32 = 0x6864_706E

    static func name(device: String, transport: UInt32, source: UInt32) -> String {
        if device.localizedCaseInsensitiveContains("AirPods Max") { return "airpodsmax" }
        if device.localizedCaseInsensitiveContains("AirPods Pro") { return "airpodspro" }
        if device.localizedCaseInsensitiveContains("AirPods") { return "airpods" }
        return switch transport {
        case kAudioDeviceTransportTypeBuiltIn: source == headphoneSource ? "headphones" : "laptopcomputer"
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: "headphones"
        case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort: "display"
        case kAudioDeviceTransportTypeAirPlay: "airplayaudio"
        case kAudioDeviceTransportTypeAggregate, kAudioDeviceTransportTypeVirtual: "waveform"
        default: "hifispeaker.fill"
        }
    }
}
