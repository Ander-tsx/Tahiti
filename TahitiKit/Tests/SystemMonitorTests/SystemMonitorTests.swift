import SwiftUI
@testable import SystemMonitor
import TahitiCore
import TahitiTestSupport
import TahitiUI
import XCTest

private actor FakeSampler: SystemSampling {
    private(set) var requests: [Bool] = []
    private var step = 0

    func sample(includingApps: Bool) -> SystemReading {
        requests.append(includingApps)
        step += 1
        var reading = SystemReading(
            processor: step == 1 ? nil : 0.3 + sin(Double(step) / 2) * 0.2,
            memory: .init(used: 6_100_000_000 + UInt64(step) * 20_000_000, total: 8_589_934_592, swap: 900_000_000),
            download: 2_340_000, upload: 86000, storage: .init(free: 61_300_000_000, total: 245_000_000_000),
            battery: .init(level: 0.82, isCharging: false, watts: 6.4, health: 0.91)
        )
        reading.apps = [
            AppUsage(name: "Safari", path: "/Applications/Safari.app", processor: 0.42, memory: 1_900_000_000),
            AppUsage(name: "Mail", path: "/System/Applications/Mail.app", processor: 1.2, memory: 640_000_000),
            AppUsage(name: "Notes", path: "/System/Applications/Notes.app", processor: 0.004, memory: 210_000_000),
        ]
        return reading
    }
}

@MainActor
final class SystemMonitorTests: XCTestCase {
    private let view = UUID()

    private let sampler = FakeSampler()

    private func makeModule() -> SystemMonitorModule {
        let context = ModuleContext(
            preferences: PreferencesStore(defaults: MemoryDefaults()), notices: NoticeCenter(), hotKeys: HotKeyCenter(),
            island: IslandState(), storageDirectory: FileManager.default.temporaryDirectory
        )
        let module = SystemMonitorModule(
            context: context, sampler: sampler, interval: (.milliseconds(4), .milliseconds(4))
        )
        module.activate()
        return module
    }

    private func eventually(_ message: String, _ condition: () -> Bool) async throws {
        for _ in 0 ..< 400 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTFail("Timed out: \(message)")
    }

    func testMeasuresOnlyWhileItCanBeSeen() async throws {
        let module = makeModule()
        XCTAssertFalse(module.isSampling)
        module.setVisible(true, id: view, includingApps: true)
        try await eventually("history") { module.processorHistory.count > 3 }
        module.setVisible(false, id: view, includingApps: true)
        XCTAssertFalse(module.isSampling)
        XCTAssertNil(module.liveActivity)
        module.settings.showsWhenClosed = true
        XCTAssertTrue(module.isSampling)
        XCTAssertNotNil(module.liveActivity)
        try await Task.sleep(for: .milliseconds(40))
        let listsApps = await sampler.requests.last
        XCTAssertEqual(listsApps, false, "The closed island has no use for the list of apps")
        module.deactivate()
        XCTAssertFalse(module.isSampling)
        XCTAssertNil(module.liveActivity)
    }

    func testAppsFollowTheChosenOrder() async throws {
        let module = makeModule()
        module.setVisible(true, id: view, includingApps: true)
        try await eventually("reading") { module.reading != nil }
        XCTAssertEqual(module.apps.first?.name, "Safari")
        module.settings.order = .processor
        XCTAssertEqual(module.apps.first?.name, "Mail")
        module.deactivate()
    }

    func testRatesNeedTwoSamples() {
        let start = ContinuousClock.now
        func counters(_ seconds: Int, busy: UInt64, received: UInt64) -> SystemCounters {
            SystemCounters(
                date: start + .seconds(seconds), busyTicks: busy, totalTicks: 100 * UInt64(seconds), received: received,
                sent: 0, processTimes: [7: UInt64(seconds) * 500_000_000]
            )
        }
        let first = counters(1, busy: 10, received: 1000)
        let second = counters(3, busy: 60, received: 5000)
        var reading = SystemReading()
        reading.compare(second, with: first)
        XCTAssertEqual(reading.processor, 0.25)
        XCTAssertEqual(reading.download, 2000)
        reading.download = nil
        reading.compare(counters(5, busy: 90, received: 0), with: second)
        XCTAssertNil(reading.download)

        let helper = "/Applications/A.app/Contents/Helpers/B.app/Contents/MacOS/B"
        let processes = [
            ProcessSample(id: 7, path: helper, time: 1_500_000_000, memory: 5),
            ProcessSample(id: 8, path: "/Applications/A.app/Contents/MacOS/A", time: 9, memory: 6),
        ]
        let apps = ProcessTable.apps(from: processes, counters: second, previous: first)
        XCTAssertEqual(apps, [AppUsage(name: "A", path: "/Applications/A.app", processor: 0.5, memory: 11)])
        XCTAssertEqual(ProcessTable.owner(of: "/usr/bin/tool"), "/usr/bin/tool")
        XCTAssertEqual(ProcessTable.name(of: "/share/claude/versions/2.1.358"), "claude")
        XCTAssertEqual(ProcessTable.name(of: "/usr/bin/python3.12"), "python3.12")
    }

    func testReadsThisMac() async {
        let sampler = SystemSampler()
        _ = await sampler.sample(includingApps: true)
        var sum = 0.0
        let end = Date(timeIntervalSinceNow: 0.4)
        while end.timeIntervalSinceNow > 0 { sum += sin(sum + 1) }
        let start = ContinuousClock.now
        let reading = await sampler.sample(includingApps: true)
        let cost = ContinuousClock.now - start
        XCTAssertGreaterThan(reading.processor ?? 0, 0)
        XCTAssertGreaterThan(reading.memory.fraction, 0.05)
        XCTAssertLessThanOrEqual(reading.memory.fraction, 1)
        XCTAssertNotNil(reading.storage)
        XCTAssertGreaterThan(reading.apps.map(\.processor).max() ?? 0, 0.4, "This very test keeps a core busy")
        XCTAssertLessThan(cost, .milliseconds(500))
        print("READING", cost, reading.memory, reading.processor ?? -1, reading.battery as Any, reading.apps.count)
    }

    func testSnapshots() async throws {
        let module = makeModule()
        module.setVisible(true, id: view, includingApps: true)
        try await eventually("history") { module.processorHistory.count > 30 }
        module.setVisible(false, id: view, includingApps: true)
        try snapshotFitted(module, name: "system")
        try snapshotWidgets(module, name: "system")
        module.settings.showsWhenClosed = true
        let settings = SystemMonitorSettingsView(module: module)
        try snapshot(
            settings,
            size: CGSize(width: 520, height: 180),
            name: "system-settings",
            background: Color(white: 0.15)
        )
        module.deactivate()
    }
}
