import Foundation
import IOKit.ps

final class BatteryMonitor: PowerMonitoring {
    private var source: CFRunLoopSource?
    private var onChange: (@MainActor () -> Void)?

    var status: PowerStatus {
        guard
            let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return PowerStatus() }
        for source in sources {
            guard
                let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                let capacity = details[kIOPSCurrentCapacityKey] as? Int
            else { continue }
            let maximum = max(details[kIOPSMaxCapacityKey] as? Int ?? 100, 1)
            return PowerStatus(
                level: capacity * 100 / maximum,
                isOnBattery: details[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue
            )
        }
        return PowerStatus()
    }

    func start(onChange: @escaping @MainActor () -> Void) {
        stop()
        self.onChange = onChange
        source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let monitor = Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.onChange?() }
        }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
    }

    func stop() {
        if let source { CFRunLoopSourceInvalidate(source) }
        source = nil
        onChange = nil
    }
}
