@testable import Alerts
import Foundation
import TahitiCore
import TahitiTestSupport
import TahitiUI

final class FakeSource<Value: Equatable>: StatusSource {
    private(set) var current: Value?
    private var onChange: (@MainActor () -> Void)?

    init(_ value: Value?) { current = value }

    var isRunning: Bool { onChange != nil }

    func start(onChange: @escaping @MainActor () -> Void) { self.onChange = onChange }
    func stop() { onChange = nil }

    func send(_ value: Value?) {
        current = value
        onChange?()
    }
}

extension SoundOutput {
    static let speakers = SoundOutput(id: "1", name: "MacBook Air Speakers", symbolName: "speaker.wave.2.fill")
    static let airPods = SoundOutput(id: "2", name: "AirPods Pro", symbolName: "airpods")
}

extension PowerReading {
    static func battery(_ level: Int, minutes: Int? = nil) -> PowerReading {
        PowerReading(battery: Battery(level: level, minutesRemaining: minutes), isOnBattery: true)
    }

    static func charging(_ level: Int, isCharged: Bool = false) -> PowerReading {
        PowerReading(
            battery: Battery(level: level, isCharging: !isCharged, isCharged: isCharged, minutesRemaining: 70),
            adapterWatts: 30
        )
    }
}

@MainActor
final class Harness {
    static let settle: Duration = .milliseconds(20)

    let power: FakeSource<PowerReading>
    let output = FakeSource<SoundOutput>(.speakers)
    let network: FakeSource<NetworkReading>
    let context: ModuleContext
    let module: AlertsModule

    init(power reading: PowerReading = .battery(72, minutes: 340), network: NetworkReading? = .wifi) {
        self.network = FakeSource(network)
        power = FakeSource(reading)
        context = ModuleContext(
            preferences: PreferencesStore(defaults: MemoryDefaults()), notices: NoticeCenter(), hotKeys: HotKeyCenter(),
            island: IslandState(), storageDirectory: FileManager.default.temporaryDirectory
        )
        module = AlertsModule(
            context: context,
            sources: StatusSources(power: power, output: output, network: self.network),
            delays: SettleDelays(
                power: Self.settle, output: Self.settle, online: Self.settle, offline: Self.settle
            )
        )
        module.activate()
    }

    var titles: [String] { module.history.map(\.title) }

    func waitUntilSettled() async throws {
        try await Task.sleep(for: Self.settle * 6)
    }
}
