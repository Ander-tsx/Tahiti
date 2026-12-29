import Foundation

struct OutputDevice: Identifiable, Equatable {
    let id: UInt32
    let name: String
    let symbolName: String
}

@MainActor
protocol AudioOutputControlling: AnyObject {
    var devices: [OutputDevice] { get }
    var currentDeviceID: UInt32? { get }
    /// From 0 to 1, or nil when the current device has no software volume.
    var volume: Double? { get }
    /// Nil when the current device cannot be muted.
    var isMuted: Bool? { get }

    func setVolume(_ volume: Double)
    func setMuted(_ isMuted: Bool)
    func select(_ id: UInt32)
    func start(onChange: @escaping @MainActor () -> Void)
    func stop()
}

@MainActor
protocol BrightnessControlling: AnyObject {
    /// From 0 to 1, or nil when there is no adjustable built-in display.
    var brightness: Double? { get }

    func setBrightness(_ brightness: Double)
    func start(onChange: @escaping @MainActor () -> Void)
    func stop()
}
