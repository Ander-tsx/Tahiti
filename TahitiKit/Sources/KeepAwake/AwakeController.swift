import Foundation
import Observation

enum AwakeEvent: Equatable {
    case started(AwakeSession.Plan)
    case ended(AwakeSession.EndReason)
    case refusedLowBattery(level: Int, threshold: Int)
    case failed
    case closedLid(ClosedLidController.Event)
}

/// Owns the current session and decides when it has to end.
@MainActor
@Observable
final class AwakeController {
    static let closedLidBatteryFloor = 20

    private(set) var session: AwakeSession?
    private(set) var power = PowerStatus()
    private(set) var apps: [RunningApp] = []
    let closedLid: ClosedLidController

    @ObservationIgnored var onEvent: (AwakeEvent) -> Void = { _ in }
    @ObservationIgnored private var settings: AwakeSettings
    @ObservationIgnored private let system: AwakeSystem
    @ObservationIgnored private var isActive = false

    init(settings: AwakeSettings, system: AwakeSystem, closedLid: ClosedLidController) {
        self.settings = settings
        self.system = system
        self.closedLid = closedLid
    }

    var batteryFloor: Int? { batteryFloor(isLidOverridden: closedLid.isEngaged) }

    /// Sleep stays disabled after a session until an administrator approves restoring it.
    var needsSleepRestored: Bool { session == nil && closedLid.isEngaged }

    func activate() {
        guard !isActive else { return }
        isActive = true
        system.power.start { [weak self] in self?.powerChanged() }
        system.apps.start { [weak self] in self?.appsChanged() }
        system.clock.start { [weak self] in self?.clockChanged() }
        power = system.power.status
        apps = system.apps.runningApps
        closedLid.onEvent = { [weak self] in self?.closedLidChanged($0) }
        closedLid.activate()
        if settings.startsAtLaunch {
            startDefault(origin: .launch)
        } else {
            startOnAdapterIfWanted()
        }
    }

    func deactivate() {
        guard isActive else { return }
        isActive = false
        system.power.stop()
        system.apps.stop()
        system.clock.stop()
        system.assertions.release()
        session = nil
        closedLid.restore()
    }

    func apply(_ newSettings: AwakeSettings) {
        let old = settings
        settings = newSettings
        guard isActive else { return }
        if old.keepsDisplayOn != newSettings.keepsDisplayOn, session != nil {
            holdAssertions()
        }
        if !newSettings.allowsClosedLid, old.allowsClosedLid { closedLid.restore() }
        if newSettings.startsOnPowerAdapter, !old.startsOnPowerAdapter { startOnAdapterIfWanted() }
        endIfNeeded()
    }

    func toggle() {
        if session == nil { startDefault(origin: .user) } else { end(.stopped) }
    }

    func start(_ plan: AwakeSession.Plan, origin: AwakeSession.Origin = .user) {
        guard isActive, !refusesForLowBattery(below: batteryFloor) else { return }
        session = AwakeSession(plan: plan, origin: origin, now: system.clock.now, uptime: system.clock.uptime)
        guard holdAssertions() else { return }
        scheduleEnd()
        onEvent(.started(plan))
        endIfNeeded()
    }

    func end(_ reason: AwakeSession.EndReason) {
        guard session != nil else { return }
        session = nil
        system.clock.cancel()
        system.assertions.release()
        onEvent(.ended(reason))
        closedLid.restore()
    }

    func toggleClosedLid() {
        if closedLid.isEngaged { return closedLid.restore() }
        // Checked first, so nobody types a password for a session that would end at once.
        if refusesForLowBattery(below: batteryFloor(isLidOverridden: true)) { return }
        if session == nil { startDefault(origin: .user) }
        if session != nil { closedLid.enable() }
    }

    private func batteryFloor(isLidOverridden: Bool) -> Int? {
        if settings.endsOnLowBattery { return settings.batteryThreshold }
        return isLidOverridden ? Self.closedLidBatteryFloor : nil
    }

    private func refusesForLowBattery(below floor: Int?) -> Bool {
        guard let floor, let level = power.batteryLevel(below: floor) else { return false }
        onEvent(.refusedLowBattery(level: level, threshold: floor))
        return true
    }

    private func startDefault(origin: AwakeSession.Origin) {
        start(settings.defaultDuration.map(AwakeSession.Plan.duration) ?? .indefinite, origin: origin)
    }

    private func startOnAdapterIfWanted() {
        guard settings.startsOnPowerAdapter, session == nil, !power.isOnBattery else { return }
        start(.indefinite, origin: .powerAdapter)
    }

    @discardableResult
    private func holdAssertions() -> Bool {
        if system.assertions.hold(keepsDisplayOn: settings.keepsDisplayOn) { return true }
        session = nil
        system.clock.cancel()
        system.assertions.release()
        onEvent(.failed)
        closedLid.restore()
        return false
    }

    private func scheduleEnd() {
        guard let endDate = session?.endDate else { return system.clock.cancel() }
        system.clock.schedule(at: endDate) { [weak self] in self?.clockChanged() }
    }

    private func clockChanged() {
        guard session != nil else { return }
        session?.realign(now: system.clock.now, uptime: system.clock.uptime)
        endIfNeeded()
        if session != nil { scheduleEnd() }
    }

    private func powerChanged() {
        let old = power
        power = system.power.status
        guard power != old else { return }
        if old.isOnBattery, !power.isOnBattery { startOnAdapterIfWanted() }
        endIfNeeded()
        if power.isOnBattery, session?.origin == .powerAdapter { end(.adapterDisconnected) }
    }

    private func closedLidChanged(_ event: ClosedLidController.Event) {
        if event == .enabled, session == nil { return closedLid.restore() }
        onEvent(.closedLid(event))
        endIfNeeded()
    }

    private func appsChanged() {
        let current = system.apps.runningApps
        if current != apps { apps = current }
        endIfNeeded()
    }

    private func endIfNeeded() {
        guard let session else { return }
        if let endDate = session.endDate, system.clock.now >= endDate {
            end(.timeUp)
        } else if case let .whileRunning(chosen) = session.plan, !isAnyRunning(chosen) {
            end(.appsQuit)
        } else if let floor = batteryFloor, let level = power.batteryLevel(below: floor) {
            end(.lowBattery(level: level))
        }
    }

    private func isAnyRunning(_ apps: [RunningApp]) -> Bool {
        apps.contains { system.apps.isRunning($0.id) }
    }
}
