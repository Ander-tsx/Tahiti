import Foundation
@testable import KeepAwake
import TahitiCore
import TahitiTestSupport
import TahitiUI

final class FakeAssertions: AssertionHolding {
    var succeeds = true
    private(set) var isHeld = false
    private(set) var keepsDisplayOn = false

    func hold(keepsDisplayOn: Bool) -> Bool {
        guard succeeds else { return false }
        isHeld = true
        self.keepsDisplayOn = keepsDisplayOn
        return true
    }

    func release() {
        isHeld = false
    }
}

final class FakePower: PowerMonitoring {
    var status = PowerStatus(level: 80, isOnBattery: true)
    private var onChange: (@MainActor () -> Void)?

    func start(onChange: @escaping @MainActor () -> Void) { self.onChange = onChange }
    func stop() { onChange = nil }

    func change(to status: PowerStatus) {
        self.status = status
        onChange?()
    }
}

final class FakeApps: AppMonitoring {
    var runningApps: [RunningApp] = []
    var hiddenIDs: Set<String> = []
    private var onChange: (@MainActor () -> Void)?

    func start(onChange: @escaping @MainActor () -> Void) { self.onChange = onChange }
    func stop() { onChange = nil }

    func isRunning(_ id: String) -> Bool {
        hiddenIDs.contains(id) || runningApps.contains { $0.id == id }
    }

    func change(to apps: [RunningApp]) {
        runningApps = apps
        onChange?()
    }
}

final class FakeClock: SessionClock {
    var now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    var uptime: TimeInterval = 1000
    private(set) var deadline: Date?
    private var action: (@MainActor () -> Void)?
    private var onChange: (@MainActor () -> Void)?

    func start(onChange: @escaping @MainActor () -> Void) { self.onChange = onChange }

    func schedule(at date: Date, action: @escaping @MainActor () -> Void) {
        deadline = date
        self.action = action
    }

    func cancel() {
        deadline = nil
        action = nil
    }

    func stop() {
        cancel()
        onChange = nil
    }

    func advance(by interval: TimeInterval) {
        now += interval
        uptime += interval
        if let deadline, now >= deadline { action?() }
    }

    /// The deadline timer is not delivered, as when the Mac was asleep.
    func sleepAndWake(for interval: TimeInterval) {
        now += interval
        uptime += interval
        onChange?()
    }

    func setClock(forwardBy interval: TimeInterval) {
        now += interval
        onChange?()
    }
}

final class FakeSleepSetting: SleepSettingRunning {
    /// Nil when it cannot be read.
    var isSleepDisabled: Bool? = false
    /// Leaves reads pending until `finishReads`, as a busy Mac would.
    var isSlow = false
    var outcome: SleepSettingOutcome? = .done
    private(set) var requests: [Bool] = []
    private(set) var cancelCount = 0
    private var reads: [@MainActor (Bool?) -> Void] = []
    private var pending: (isDisabled: Bool, completion: @MainActor (SleepSettingOutcome) -> Void)?

    func readSleepDisabled(completion: @escaping @MainActor (Bool?) -> Void) {
        if isSlow { reads.append(completion) } else { completion(isSleepDisabled) }
    }

    func finishReads() {
        isSlow = false
        reads.forEach { $0(isSleepDisabled) }
        reads = []
    }

    func setSleepDisabled(_ isDisabled: Bool, completion: @escaping @MainActor (SleepSettingOutcome) -> Void) {
        requests.append(isDisabled)
        pending = (isDisabled, completion)
        if let outcome { finish(outcome) }
    }

    func cancel() {
        cancelCount += 1
        finish(.cancelled)
    }

    func finish(_ outcome: SleepSettingOutcome) {
        guard let pending else { return }
        self.pending = nil
        if outcome == .done { isSleepDisabled = pending.isDisabled }
        pending.completion(outcome)
    }
}

@MainActor
final class Harness {
    let assertions = FakeAssertions()
    let power = FakePower()
    let apps = FakeApps()
    let clock = FakeClock()
    let sleepSetting = FakeSleepSetting()
    let context: ModuleContext
    private var modules: [KeepAwakeModule] = []

    init() {
        context = ModuleContext(
            preferences: PreferencesStore(defaults: MemoryDefaults()), notices: NoticeCenter(), hotKeys: HotKeyCenter(),
            island: IslandState(), storageDirectory: FileManager.default.temporaryDirectory
        )
    }

    func makeModule(_ settings: AwakeSettings = AwakeSettings()) -> KeepAwakeModule {
        context.preferences.save(settings, for: KeepAwakeModule.settingsKey)
        let system = AwakeSystem(assertions: assertions, power: power, apps: apps, clock: clock)
        let module = KeepAwakeModule(context: context, system: system, sleepSetting: sleepSetting)
        modules.append(module)
        return module
    }

    func makeActiveModule(_ settings: AwakeSettings = AwakeSettings()) -> KeepAwakeModule {
        let module = makeModule(settings)
        module.activate()
        return module
    }

    var hasMarker: Bool {
        context.preferences.load(Bool.self, for: ClosedLidController.markerKey) ?? false
    }

    func setMarker() {
        context.preferences.save(true, for: ClosedLidController.markerKey)
    }
}

extension RunningApp {
    static let finder = RunningApp(id: "com.apple.finder", name: "Finder")
    static let safari = RunningApp(id: "com.apple.Safari", name: "Safari")
    static let terminal = RunningApp(id: "com.apple.Terminal", name: "Terminal")
}
