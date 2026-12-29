import Darwin
import Foundation

struct ProcessSample: Sendable {
    let id: pid_t
    let path: String
    /// Nanoseconds of processor time since it started.
    let time: UInt64
    let memory: UInt64
}

/// The processes of this user. The system does not share the figures of the others.
enum ProcessTable {
    /// Processor time is counted in ticks of the machine's clock.
    private static let nanosecondsPerTick: Double = {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        return info.denom > 0 ? Double(info.numer) / Double(info.denom) : 1
    }()

    static func current() -> [ProcessSample] {
        let room = Int(proc_listallpids(nil, 0)) + 32
        var ids = [pid_t](repeating: 0, count: room)
        let count = Int(proc_listallpids(&ids, Int32(room * MemoryLayout<pid_t>.size)))
        guard count > 0 else { return [] }
        var buffer = [UInt8](repeating: 0, count: Int(MAXPATHLEN) * 4)
        return ids.prefix(count).compactMap { id in
            var usage = rusage_info_v4()
            let status = withUnsafeMutablePointer(to: &usage) { pointer in
                pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(id, RUSAGE_INFO_V4, $0)
                }
            }
            guard status == 0 else { return nil }
            let length = Int(proc_pidpath(id, &buffer, UInt32(buffer.count)))
            guard length > 0, let path = String(bytes: buffer.prefix(length), encoding: .utf8) else { return nil }
            let time = Double(usage.ri_user_time + usage.ri_system_time) * nanosecondsPerTick
            return ProcessSample(
                id: id, path: path, time: UInt64(time), memory: usage.ri_phys_footprint
            )
        }
    }

    static func apps(
        from processes: [ProcessSample], counters: SystemCounters, previous: SystemCounters?
    ) -> [AppUsage] {
        let nanoseconds = previous.map { (counters.date - $0.date) / .nanoseconds(1) } ?? 0
        var apps: [String: AppUsage] = [:]
        for process in processes {
            let path = owner(of: process.path)
            var processor = 0.0
            if nanoseconds > 0, let earlier = previous?.processTimes[process.id], process.time >= earlier {
                processor = Double(process.time - earlier) / nanoseconds
            }
            let name = name(of: path)
            var app = apps[path] ?? AppUsage(name: name, path: path, processor: 0, memory: 0)
            app.processor += processor
            app.memory += process.memory
            apps[path] = app
        }
        return Array(apps.values)
    }

    /// Some tools install each release in a file named after its version, such as `tool/versions/2.1`.
    static func name(of path: String) -> String {
        let parts = path.split(separator: "/").map(String.init)
        guard let last = parts.last else { return path }
        if last.hasSuffix(".app") { return String(last.dropLast(4)) }
        guard last.first?.isNumber ?? false else { return last }
        return parts.last { $0.first?.isNumber == false && $0 != "versions" && $0 != "bin" } ?? last
    }

    /// The outermost app that contains the executable, so that helpers count as their app.
    static func owner(of path: String) -> String {
        guard let end = path.range(of: ".app/")?.lowerBound else { return path }
        return path[..<end] + ".app"
    }
}
