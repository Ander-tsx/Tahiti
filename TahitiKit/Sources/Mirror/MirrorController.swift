import AppKit
import Observation
import TahitiCore
import TahitiUI

/// Runs the camera only while the mirror is on screen: its view exists, the island is open and nothing covers it.
@MainActor
@Observable
final class MirrorController {
    /// Reasons why the island is open but cannot be seen.
    private enum Cover {
        case displaySleep, screenLock, otherUser
    }

    enum Status: Equatable {
        case off, starting, running, noCamera, failed
    }

    private static let settingsKey = "mirror.settings"

    var settings: MirrorSettings {
        didSet {
            guard settings != oldValue else { return }
            preferences.save(settings, for: Self.settingsKey)
            if settings.cameraID != oldValue.cameraID { update() }
        }
    }

    private(set) var status = Status.off
    private(set) var access: CameraAccess = .notDetermined
    var isAuthorized: Bool { access == .authorized }
    private(set) var devices: [CameraDevice] = []
    private(set) var activeDeviceID: String?

    @ObservationIgnored let camera: any CameraService
    @ObservationIgnored private let preferences: PreferencesStore
    @ObservationIgnored private let island: IslandState
    @ObservationIgnored private let open: (URL) -> Void
    @ObservationIgnored private var visibleViews: Set<UUID> = []
    @ObservationIgnored private var isActive = false
    @ObservationIgnored private var covers: Set<Cover> = []
    @ObservationIgnored private var isTrackingIsland = false
    @ObservationIgnored private var startCount = 0
    @ObservationIgnored private var coverObservers: [(center: NotificationCenter, token: NSObjectProtocol)] = []

    init(
        context: ModuleContext,
        camera: any CameraService = SystemCameraService(),
        open: @escaping (URL) -> Void = { NSWorkspace.shared.open($0) }
    ) {
        preferences = context.preferences
        island = context.island
        self.camera = camera
        self.open = open
        settings = context.preferences.load(for: Self.settingsKey) ?? MirrorSettings()
    }

    func activate() {
        isActive = true
        access = camera.access
        covers = []
        let workspace = NSWorkspace.shared.notificationCenter
        observe(
            .displaySleep,
            in: workspace,
            from: NSWorkspace.screensDidSleepNotification,
            to: NSWorkspace.screensDidWakeNotification
        )
        observe(
            .otherUser,
            in: workspace,
            from: NSWorkspace.sessionDidResignActiveNotification,
            to: NSWorkspace.sessionDidBecomeActiveNotification
        )
        observe(
            .screenLock,
            in: DistributedNotificationCenter.default(),
            from: .init("com.apple.screenIsLocked"),
            to: .init("com.apple.screenIsUnlocked")
        )
        trackIsland()
    }

    func deactivate() {
        isActive = false
        coverObservers.forEach { $0.center.removeObserver($0.token) }
        coverObservers = []
        update()
    }

    func viewAppeared(_ id: UUID) {
        visibleViews.insert(id)
        access = camera.access
        update()
    }

    func viewDisappeared(_ id: UUID) {
        visibleViews.remove(id)
        update()
    }

    func allowAccess() async {
        if camera.access == .notDetermined {
            await camera.requestAccess()
        } else if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
            open(url)
        }
        access = camera.access
        update()
    }

    func setPinned(_ isPinned: Bool) {
        island.isPinned = isPinned
    }

    func retry() {
        activeDeviceID = nil
        update()
    }

    private var shouldRun: Bool {
        isActive && !visibleViews.isEmpty && island.isExpanded && covers.isEmpty
    }

    private func update() {
        guard shouldRun else { return turnOff() }
        access = camera.access
        guard access == .authorized else { return turnOff() }
        if status == .off {
            camera.startObserving(
                devicesChanged: { [weak self] in self?.update() },
                failed: { [weak self] in self?.captureFailed() }
            )
        }
        devices = camera.devices()
        guard let device = preferredDevice else {
            camera.stop()
            activeDeviceID = nil
            status = .noCamera
            return
        }
        guard device.id != activeDeviceID else { return }
        start(device)
    }

    private var preferredDevice: CameraDevice? {
        devices.first { $0.id == settings.cameraID } ?? devices.first { $0.kind == .builtIn } ?? devices.first
    }

    private func start(_ device: CameraDevice) {
        activeDeviceID = device.id
        status = .starting
        startCount += 1
        let number = startCount
        Task {
            let isRunning = await camera.start(deviceID: device.id)
            guard status == .starting, number == startCount else { return }
            if isRunning {
                status = .running
            } else {
                captureFailed()
            }
        }
    }

    private func captureFailed() {
        guard status != .off else { return }
        camera.stop()
        status = .failed
    }

    private func turnOff() {
        guard status != .off else { return }
        camera.stop()
        camera.stopObserving()
        activeDeviceID = nil
        status = .off
    }

    /// Observed here rather than in the view, which may stop updating once its window is hidden.
    private func trackIsland() {
        update()
        guard isActive, !isTrackingIsland else { return }
        isTrackingIsland = true
        withObservationTracking {
            _ = island.isExpanded
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.isTrackingIsland = false
                self?.trackIsland()
            }
        }
    }

    private func observe(
        _ cover: Cover, in center: NotificationCenter, from start: Notification.Name, to end: Notification.Name
    ) {
        for (name, isCovered) in [(start, true), (end, false)] {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if isCovered { self.covers.insert(cover) } else { self.covers.remove(cover) }
                    self.update()
                }
            }
            coverObservers.append((center, token))
        }
    }
}
