import Foundation

enum MediaCommand: Equatable, Sendable {
    case togglePlayPause
    case next
    case previous
    case seek(TimeInterval)
}

enum MediaSourceEvent: Equatable, Sendable {
    case playing(NowPlaying)
    case nothingPlaying
    /// The source gave up. Starting it again is the only way to recover.
    case unavailable
}

@MainActor
protocol MediaSource: AnyObject {
    func start(onEvent: @escaping @MainActor (MediaSourceEvent) -> Void)
    /// Releases every resource. No event is delivered afterwards.
    func stop()
    func perform(_ command: MediaCommand)
}
