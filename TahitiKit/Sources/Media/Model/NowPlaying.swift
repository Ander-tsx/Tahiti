import Foundation

struct MediaControls: OptionSet, Sendable {
    let rawValue: Int

    static let playPause = MediaControls(rawValue: 1 << 0)
    static let next = MediaControls(rawValue: 1 << 1)
    static let previous = MediaControls(rawValue: 1 << 2)
    static let seek = MediaControls(rawValue: 1 << 3)
    static let all: MediaControls = [.playPause, .next, .previous, .seek]
}

struct NowPlaying: Equatable, Sendable {
    struct Track: Equatable, Sendable {
        var title: String
        var artist: String?
        var album: String?
    }

    var track: Track
    /// Bundle identifier of the app the user knows, for example Safari rather than its media helper.
    var sourceID: String?
    var artwork: Artwork?
    var isPlaying: Bool
    /// Nil for live streams.
    var duration: TimeInterval?
    var clock: PlaybackClock
    var controls: MediaControls = .all
}
