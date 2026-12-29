import Foundation
import Observation

struct SettleDelays {
    var power: Duration = .seconds(1)
    var output: Duration = .seconds(1)
    var online: Duration = .seconds(1)
    /// Wi-Fi often drops for a moment when roaming or waking.
    var offline: Duration = .seconds(5)
}

/// Shows live status right away, and reports events only after a change has settled.
@MainActor
@Observable
final class StatusModel {
    private(set) var power: PowerReading?
    private(set) var output: SoundOutput?
    private(set) var network: NetworkReading?

    @ObservationIgnored var onEvent: (AlertEvent) -> Void = { _ in }
    @ObservationIgnored private var settings: AlertsSettings
    @ObservationIgnored private let sources: StatusSources
    @ObservationIgnored private let delays: SettleDelays
    @ObservationIgnored private var rules = PowerRules()
    @ObservationIgnored private var settledOutput: SoundOutput?
    @ObservationIgnored private var settledNetwork: NetworkReading?
    @ObservationIgnored private let powerDebouncer = Debouncer()
    @ObservationIgnored private let outputDebouncer = Debouncer()
    @ObservationIgnored private let networkDebouncer = Debouncer()

    init(settings: AlertsSettings, sources: StatusSources, delays: SettleDelays) {
        self.settings = settings
        self.sources = sources
        self.delays = delays
    }

    func activate() {
        sources.power.start { [weak self] in self?.powerChanged() }
        sources.output.start { [weak self] in self?.outputChanged() }
        sources.network.start { [weak self] in self?.networkChanged() }
        power = sources.power.current
        output = sources.output.current
        network = sources.network.current
        rules.rebase(to: power, settings: settings)
        settledOutput = output
        settledNetwork = network
    }

    func deactivate() {
        sources.power.stop()
        sources.output.stop()
        sources.network.stop()
        [powerDebouncer, outputDebouncer, networkDebouncer].forEach { $0.cancel() }
    }

    func apply(_ settings: AlertsSettings) {
        self.settings = settings
        rules.rebase(to: power, settings: settings)
    }

    private func powerChanged() {
        let reading = sources.power.current
        guard reading != power else { return }
        power = reading
        powerDebouncer.schedule(after: delays.power) { [weak self] in self?.settlePower() }
    }

    private func settlePower() {
        guard let power else { return }
        for event in rules.events(for: power, settings: settings) {
            report(event)
        }
    }

    private func outputChanged() {
        output = sources.output.current
        outputDebouncer.schedule(after: delays.output) { [weak self] in self?.settleOutput() }
    }

    private func settleOutput() {
        guard let output, output.id != settledOutput?.id else { return }
        settledOutput = output
        report(.outputChanged(output))
    }

    private func networkChanged() {
        network = sources.network.current
        let delay = network == .offline ? delays.offline : delays.online
        networkDebouncer.schedule(after: delay) { [weak self] in self?.settleNetwork() }
    }

    private func settleNetwork() {
        guard let network else { return }
        let old = settledNetwork
        // At login Wi-Fi may still be joining. Being offline from the start is not a loss to recover from.
        if old == nil, network == .offline { return }
        settledNetwork = network
        guard let old, (old == .offline) != (network == .offline) else { return }
        report(network == .offline ? .networkLost : .networkRestored(network))
    }

    private func report(_ event: AlertEvent) {
        if settings.allows(event) { onEvent(event) }
    }
}
