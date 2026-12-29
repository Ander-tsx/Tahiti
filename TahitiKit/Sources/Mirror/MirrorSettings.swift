struct MirrorSettings: Codable, Equatable, Sendable {
    static let zoomRange = 1.0 ... 3.0

    /// Nil follows the first available camera.
    var cameraID: String?
    var shape = MirrorShape.wide
    var zoom = 1.0
}

enum MirrorShape: String, Codable, CaseIterable, Sendable {
    case wide, square, circle
}
