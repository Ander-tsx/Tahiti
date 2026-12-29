import Darwin
import Foundation
import IOKit
import IOKit.ps

protocol SystemSampling: Sendable {
    /// Listing the apps costs more than the rest, so it is optional.
    func sample(includingApps: Bool) async -> SystemReading
}

/// Reads the counters of the system. Nothing here needs special permissions.
actor SystemSampler: SystemSampling {
    private var previous: SystemCounters?

    func sample(includingApps: Bool) -> SystemReading {
        let processes = includingApps ? ProcessTable.current() : []
        let ticks = Self.processorTicks()
        let traffic = Self.traffic()
        let counters = SystemCounters(
            date: .now, busyTicks: ticks.busy, totalTicks: ticks.total, received: traffic.received, sent: traffic.sent,
            processTimes: Dictionary(processes.map { ($0.id, $0.time) }, uniquingKeysWith: { first, _ in first })
        )
        var reading = SystemReading(memory: Self.memory(), storage: Self.storage(), battery: Self.battery())
        reading.heat = ProcessInfo.processInfo.thermalState
        if let previous { reading.compare(counters, with: previous) }
        reading.apps = ProcessTable.apps(from: processes, counters: counters, previous: previous)
        previous = counters
        return reading
    }

    // MARK: Sources

    private static func processorTicks() -> (busy: UInt64, total: UInt64) {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard status == KERN_SUCCESS else { return (0, 0) }
        let ticks = info.cpu_ticks
        let busy = UInt64(ticks.0) + UInt64(ticks.1) + UInt64(ticks.3)
        return (busy, busy + UInt64(ticks.2))
    }

    /// Counts what Activity Monitor calls used memory: apps, wired and compressed.
    private static func memory() -> SystemReading.Memory {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        var memory = SystemReading.Memory(total: ProcessInfo.processInfo.physicalMemory)
        guard status == KERN_SUCCESS else { return memory }
        let apps = UInt64(info.internal_page_count) - min(
            UInt64(info.purgeable_count),
            UInt64(info.internal_page_count)
        )
        let pages = apps + UInt64(info.wire_count) + UInt64(info.compressor_page_count)
        memory.used = min(pages * UInt64(getpagesize()), memory.total)
        var swap = xsw_usage()
        if read("vm.swapusage", into: &swap) { memory.swap = swap.xsu_used }
        var level: Int32 = 1
        if read("kern.memorystatus_vm_pressure_level", into: &level) {
            memory.pressure = .init(rawValue: Int(level)) ?? .normal
        }
        return memory
    }

    private static func read<Value: BitwiseCopyable>(_ name: String, into value: inout Value) -> Bool {
        var size = MemoryLayout<Value>.size
        return sysctlbyname(name, &value, &size, nil, 0) == 0
    }

    /// Bytes through Wi-Fi and Ethernet. A VPN would count the same bytes twice.
    private static func traffic() -> (received: UInt64, sent: UInt64) {
        var name = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var size = 0
        guard sysctl(&name, UInt32(name.count), nil, &size, nil, 0) == 0 else { return (0, 0) }
        var bytes = [UInt8](repeating: 0, count: size)
        guard sysctl(&name, UInt32(name.count), &bytes, &size, nil, 0) == 0 else { return (0, 0) }
        var received: UInt64 = 0
        var sent: UInt64 = 0
        bytes.withUnsafeBytes { raw in
            var offset = 0
            while offset + MemoryLayout<if_msghdr>.size <= size {
                let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
                guard header.ifm_msglen > 0 else { return }
                if Int32(header.ifm_type) == RTM_IFINFO2, offset + MemoryLayout<if_msghdr2>.size <= size {
                    let details = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    if isPhysical(details.ifm_index) {
                        received += details.ifm_data.ifi_ibytes
                        sent += details.ifm_data.ifi_obytes
                    }
                }
                offset += Int(header.ifm_msglen)
            }
        }
        return (received, sent)
    }

    private static func isPhysical(_ index: UInt16) -> Bool {
        var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
        guard if_indextoname(UInt32(index), &name) != nil else { return false }
        return name.starts(with: "en".utf8.map(CChar.init(bitPattern:)))
    }

    private static func storage() -> SystemReading.Storage? {
        let keys: Set<URLResourceKey> = [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]
        guard let values = try? URL(filePath: "/System/Volumes/Data").resourceValues(forKeys: keys),
              let free = values.volumeAvailableCapacityForImportantUsage, let total = values.volumeTotalCapacity
        else { return nil }
        return .init(free: free, total: Int64(total))
    }

    private static func battery() -> SystemReading.Battery? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        func value(_ key: String) -> Any? {
            IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        }
        guard let level = value("CurrentCapacity") as? Int, let full = value("MaxCapacity") as? Int, full > 0 else {
            return nil
        }
        var battery = SystemReading.Battery(
            level: Double(level) / Double(full), isCharging: value("IsCharging") as? Bool ?? false
        )
        if let current = (value("InstantAmperage") as? NSNumber)?.int64Value, let volts = value("Voltage") as? Int {
            battery.watts = abs(Double(current) * Double(volts)) / 1_000_000
        }
        let capacity = value("NominalChargeCapacity") as? Int ?? value("AppleRawMaxCapacity") as? Int
        if let capacity, let design = value("DesignCapacity") as? Int, design > 0 {
            battery.health = min(Double(capacity) / Double(design), 1)
        }
        return battery
    }
}

extension SystemReading {
    /// Works out the rates between two samples.
    mutating func compare(_ counters: SystemCounters, with previous: SystemCounters) {
        if counters.totalTicks > previous.totalTicks, counters.busyTicks >= previous.busyTicks {
            let total = counters.totalTicks - previous.totalTicks
            processor = min(Double(counters.busyTicks - previous.busyTicks) / Double(total), 1)
        }
        let seconds = (counters.date - previous.date) / .seconds(1)
        // Counters start again when an interface goes away.
        guard seconds > 0, counters.received >= previous.received, counters.sent >= previous.sent else { return }
        download = Double(counters.received - previous.received) / seconds
        upload = Double(counters.sent - previous.sent) / seconds
    }
}
