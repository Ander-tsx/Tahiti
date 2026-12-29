import AVFoundation

@MainActor
final class SystemCameraService: CameraService {
    private lazy var capture = CaptureSession()
    private var observers: [NSObjectProtocol] = []

    private(set) lazy var previewLayer: CALayer = {
        let layer = AVCaptureVideoPreviewLayer(session: capture.session)
        layer.videoGravity = .resizeAspectFill
        return layer
    }()

    var access: CameraAccess {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: .authorized
        case .notDetermined: .notDetermined
        case .restricted: .restricted
        case .denied: .denied
        @unknown default: .denied
        }
    }

    func requestAccess() async {
        _ = await AVCaptureDevice.requestAccess(for: .video)
    }

    func devices() -> [CameraDevice] {
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .continuityCamera, .external], mediaType: .video,
            position: .unspecified
        )
        return discovery.devices.map { device in
            let kind: CameraDevice.Kind = if device.isContinuityCamera {
                .continuity
            } else {
                device.deviceType == .builtInWideAngleCamera ? .builtIn : .external
            }
            return CameraDevice(id: device.uniqueID, name: device.localizedName, kind: kind)
        }
    }

    func start(deviceID: String) async -> Bool {
        // The layer must be attached first so its connection exists when mirroring is configured.
        _ = previewLayer
        return await capture.start(deviceID: deviceID)
    }

    func stop() {
        capture.stop()
    }

    func startObserving(devicesChanged: @escaping @MainActor () -> Void, failed: @escaping @MainActor () -> Void) {
        stopObserving()
        observe(AVCaptureDevice.wasConnectedNotification, action: devicesChanged)
        observe(AVCaptureDevice.wasDisconnectedNotification, action: devicesChanged)
        observe(AVCaptureSession.runtimeErrorNotification, object: capture.session, action: failed)
    }

    func stopObserving() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
    }

    private func observe(_ name: Notification.Name, object: Any? = nil, action: @escaping @MainActor () -> Void) {
        observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: .main) { _ in
            MainActor.assumeIsolated(action)
        })
    }
}
