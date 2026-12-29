import AppKit
@testable import Mirror

@MainActor
final class FakeCameraService: CameraService {
    var access = CameraAccess.authorized
    var accessAfterRequest = CameraAccess.authorized
    var connected = [CameraDevice(id: "front", name: "FaceTime HD Camera", kind: .builtIn)]
    var canStart = true
    /// Leaves starts pending until `finishStart`, as a slow camera would.
    var isSlow = false
    private(set) var requestCount = 0
    private(set) var runningDeviceID: String?
    private(set) var startedIDs: [String] = []
    private(set) var isObserving = false
    private var pending: [CheckedContinuation<Bool, Never>] = []
    private var devicesChanged: (@MainActor () -> Void)?
    private var failed: (@MainActor () -> Void)?

    let previewLayer: CALayer = {
        let layer = CAGradientLayer()
        layer.colors = [NSColor.systemIndigo.cgColor, NSColor.systemPink.cgColor, NSColor.systemOrange.cgColor]
        return layer
    }()

    func requestAccess() async {
        requestCount += 1
        access = accessAfterRequest
    }

    func devices() -> [CameraDevice] { connected }

    func start(deviceID: String) async -> Bool {
        startedIDs.append(deviceID)
        if isSlow { return await withCheckedContinuation { pending.append($0) } }
        if canStart { runningDeviceID = deviceID }
        return canStart
    }

    func finishStart(_ succeeded: Bool) {
        pending.removeFirst().resume(returning: succeeded)
    }

    func stop() { runningDeviceID = nil }

    func startObserving(devicesChanged: @escaping @MainActor () -> Void, failed: @escaping @MainActor () -> Void) {
        isObserving = true
        self.devicesChanged = devicesChanged
        self.failed = failed
    }

    func stopObserving() {
        isObserving = false
        devicesChanged = nil
        failed = nil
    }

    func connect(_ devices: [CameraDevice]) {
        connected = devices
        devicesChanged?()
    }

    func fail() { failed?() }
}
