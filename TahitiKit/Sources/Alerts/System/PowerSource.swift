import Foundation
import IOKit.ps

final class PowerSource: StatusSource {
    private var source: CFRunLoopSource?
    private var onChange: (@MainActor () -> Void)?

    var current: PowerReading? {
        guard
            let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        let internalBattery = sources
            .compactMap { IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] }
            .first { $0[kIOPSTypeKey] as? String == kIOPSInternalBatteryType }
        let adapter = IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() as? [String: Any]
        return Self.reading(internalBattery: internalBattery, adapter: adapter)
    }

    func start(onChange: @escaping @MainActor () -> Void) {
        stop()
        self.onChange = onChange
        source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let power = Unmanaged<PowerSource>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { power.onChange?() }
        }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
    }

    func stop() {
        if let source { CFRunLoopSourceInvalidate(source) }
        source = nil
        onChange = nil
    }

    nonisolated static func reading(internalBattery: [String: Any]?, adapter: [String: Any]?) -> PowerReading {
        guard let details = internalBattery, let capacity = details[kIOPSCurrentCapacityKey] as? Int else {
            return PowerReading()
        }
        let isOnBattery = details[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue
        let isCharging = details[kIOPSIsChargingKey] as? Bool ?? false
        let minutes = details[isOnBattery ? kIOPSTimeToEmptyKey : kIOPSTimeToFullChargeKey] as? Int ?? 0
        let battery = PowerReading.Battery(
            level: capacity * 100 / max(details[kIOPSMaxCapacityKey] as? Int ?? 100, 1),
            isCharging: isCharging,
            isCharged: details[kIOPSIsChargedKey] as? Bool ?? false,
            minutesRemaining: minutes > 0 && (isOnBattery || isCharging) ? minutes : nil
        )
        return PowerReading(
            battery: battery,
            isOnBattery: isOnBattery,
            adapterWatts: isOnBattery ? nil : adapter?[kIOPSPowerAdapterWattsKey] as? Int
        )
    }
}
