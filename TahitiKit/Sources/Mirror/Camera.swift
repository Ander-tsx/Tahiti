import QuartzCore

enum CameraAccess: Equatable, Sendable {
    case notDetermined, denied, restricted, authorized
}

struct CameraDevice: Identifiable, Equatable, Sendable {
    enum Kind: Sendable { case builtIn, continuity, external }

    let id: String
    let name: String
    let kind: Kind
}

@MainActor
protocol CameraService: AnyObject {
    var access: CameraAccess { get }
    /// Shows live frames only between `start` and `stop`.
    var previewLayer: CALayer { get }

    func requestAccess() async
    func devices() -> [CameraDevice]
    /// Returns false when the camera could not start or `stop` was called meanwhile.
    func start(deviceID: String) async -> Bool
    func stop()
    func startObserving(devicesChanged: @escaping @MainActor () -> Void, failed: @escaping @MainActor () -> Void)
    func stopObserving()
}
