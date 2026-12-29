/// Turns settled power readings into events, once per crossing.
struct PowerRules {
    private var previous: PowerReading?
    private var reportedLevel = Int.max
    private var didReportCharged = false

    /// Treats the current state as already known, so it causes no events.
    mutating func rebase(to reading: PowerReading?, settings: AlertsSettings) {
        previous = reading
        guard let reading, let battery = reading.battery else { return }
        reportedLevel = reading.isOnBattery ? settings.reachedLevel(battery.level) ?? .max : .max
        didReportCharged = battery.isFull && !reading.isOnBattery
    }

    mutating func events(for reading: PowerReading, settings: AlertsSettings) -> [AlertEvent] {
        guard let previous, previous.battery != nil, let battery = reading.battery else {
            rebase(to: reading, settings: settings)
            return []
        }
        self.previous = reading
        return reading.isOnBattery
            ? dischargingEvents(battery, wasOnBattery: previous.isOnBattery, settings: settings)
            : chargingEvents(battery, reading: reading, wasOnBattery: previous.isOnBattery)
    }

    private mutating func dischargingEvents(
        _ battery: PowerReading.Battery, wasOnBattery: Bool, settings: AlertsSettings
    ) -> [AlertEvent] {
        didReportCharged = false
        if let reached = settings.reachedLevel(battery.level), reached < reportedLevel {
            reportedLevel = reached
            if settings.lowBattery {
                return [.lowBattery(level: battery.level, isCritical: reached == settings.criticalBatteryLevel)]
            }
        }
        return wasOnBattery ? [] : [.chargerDisconnected(level: battery.level)]
    }

    private mutating func chargingEvents(
        _ battery: PowerReading.Battery, reading: PowerReading, wasOnBattery: Bool
    ) -> [AlertEvent] {
        reportedLevel = .max
        if wasOnBattery {
            didReportCharged = battery.isFull
            return [.chargerConnected(reading)]
        }
        guard battery.isFull, !didReportCharged else { return [] }
        didReportCharged = true
        return [.charged]
    }
}

private extension AlertsSettings {
    /// The lowest warning level at or above `level`.
    func reachedLevel(_ level: Int) -> Int? {
        [criticalBatteryLevel, lowBatteryLevel].filter { level <= $0 }.min()
    }
}

extension PowerReading.Battery {
    var isFull: Bool { isCharged || level >= 100 }
}
