import Foundation

struct PowerReading: Codable, Equatable {
    struct Battery: Codable, Equatable {
        var level: Int
        var isCharging = false
        var isCharged = false
        /// Until empty or full, or nil while macOS is still estimating.
        var minutesRemaining: Int?
    }

    /// Nil on Macs without a battery.
    var battery: Battery?
    var isOnBattery = false
    var adapterWatts: Int?
}

struct SoundOutput: Equatable {
    let id: String
    let name: String
    let symbolName: String
}

enum NetworkReading: Equatable {
    case wifi, ethernet, other, offline
}

@MainActor
protocol StatusSource<Value>: AnyObject {
    associatedtype Value: Equatable
    /// Nil until the first reading, or when nothing is available.
    var current: Value? { get }
    func start(onChange: @escaping @MainActor () -> Void)
    func stop()
}

@MainActor
struct StatusSources {
    let power: any StatusSource<PowerReading>
    let output: any StatusSource<SoundOutput>
    let network: any StatusSource<NetworkReading>

    static func live() -> StatusSources {
        StatusSources(power: PowerSource(), output: SoundOutputSource(), network: NetworkSource())
    }
}
