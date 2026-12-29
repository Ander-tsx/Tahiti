import Foundation

/// Folds the adapter's full and partial payloads into complete snapshots.
struct PayloadReducer {
    private var payload: [String: Any] = [:]
    private var artwork: Artwork?
    private var clock: PlaybackClock?
    private var report: PositionReport?

    /// Returns nil when the line carries nothing usable.
    mutating func apply(_ line: Data, now: Date) -> MediaSourceEvent? {
        guard let message = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              message["type"] as? String == "data"
        else { return nil }
        let isDiff = message["diff"] as? Bool ?? false
        let update = message["payload"] as? [String: Any]
        if isDiff, update == nil { return nil }
        merge(update ?? [:], isDiff: isDiff)
        return snapshot(now: now)
    }

    private mutating func merge(_ update: [String: Any], isDiff: Bool) {
        if !isDiff { payload = [:] }
        for (key, value) in update where key != Key.artwork {
            payload[key] = value is NSNull ? nil : value
        }
        if let encoded = update[Key.artwork] as? String {
            updateArtwork(encoded)
        } else if !isDiff || update.keys.contains(Key.artwork) {
            artwork = nil
        }
    }

    private mutating func updateArtwork(_ encoded: String) {
        let id = encoded.hashValue
        guard artwork?.id != id else { return }
        artwork = Data(base64Encoded: encoded, options: .ignoreUnknownCharacters).flatMap { Artwork(data: $0, id: id) }
    }

    private mutating func snapshot(now: Date) -> MediaSourceEvent {
        guard let title = text(Key.title) else {
            self = PayloadReducer()
            return .nothingPlaying
        }
        let isPlaying = payload[Key.playing] as? Bool ?? false
        let duration = seconds(Key.duration).flatMap { $0 > 0 ? $0 : nil }
        let track = NowPlaying.Track(title: title, artist: text(Key.artist), album: text(Key.album))
        return .playing(NowPlaying(
            track: track,
            sourceID: text(Key.parentBundleID) ?? text(Key.bundleID),
            artwork: artwork,
            isPlaying: isPlaying,
            duration: duration,
            clock: updateClock(track: track, isPlaying: isPlaying, now: now),
            controls: controls(isSeekable: duration != nil)
        ))
    }

    /// Players often report a play state change before, or without, a new position. The running clock bridges the gap.
    private mutating func updateClock(track: NowPlaying.Track, isPlaying: Bool, now: Date) -> PlaybackClock {
        let reportedRate = (payload[Key.rate] as? Double).flatMap { $0 > 0 ? $0 : nil } ?? 1
        let rate = isPlaying ? reportedRate : 0
        let newReport = PositionReport(
            track: track,
            elapsed: seconds(Key.elapsed),
            timestamp: seconds(Key.timestamp)
        )
        let updated: PlaybackClock
        if let clock, newReport == report {
            updated = clock.rate == rate ? clock : clock.rebased(at: now, rate: rate)
        } else {
            let anchor = newReport.timestamp.map(Date.init(timeIntervalSince1970:)) ?? now
            updated = PlaybackClock(elapsed: newReport.elapsed ?? 0, anchor: min(anchor, now), rate: rate)
        }
        clock = updated
        report = newReport
        return updated
    }

    private func controls(isSeekable: Bool) -> MediaControls {
        var controls = MediaControls.all
        if let commands = payload[Key.commands] as? [[String: Any]], !commands.isEmpty {
            let enabled = Set(commands.filter { $0["enabled"] as? Bool ?? true }.compactMap { $0["id"] as? Int })
            controls = []
            if enabled.contains(RemoteCommand.togglePlayPause) { controls.insert(.playPause) }
            if enabled.contains(RemoteCommand.next) { controls.insert(.next) }
            if enabled.contains(RemoteCommand.previous) { controls.insert(.previous) }
            if enabled.contains(RemoteCommand.changePosition) { controls.insert(.seek) }
        }
        if !isSeekable { controls.remove(.seek) }
        return controls
    }

    private func text(_ key: String) -> String? {
        let value = (payload[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return value?.isEmpty == false ? value : nil
    }

    private func seconds(_ key: String) -> TimeInterval? {
        (payload[key] as? Double).map { $0 / 1_000_000 }
    }

    private struct PositionReport: Equatable {
        let track: NowPlaying.Track
        let elapsed: TimeInterval?
        let timestamp: TimeInterval?
    }

    private enum Key {
        static let title = "title"
        static let artist = "artist"
        static let album = "album"
        static let artwork = "artworkData"
        static let bundleID = "bundleIdentifier"
        static let parentBundleID = "parentApplicationBundleIdentifier"
        static let playing = "playing"
        static let rate = "playbackRate"
        static let duration = "durationMicros"
        static let elapsed = "elapsedTimeMicros"
        static let timestamp = "timestampEpochMicros"
        static let commands = "supportedCommands"
    }
}

/// MediaRemote command numbers.
enum RemoteCommand {
    static let togglePlayPause = 2
    static let next = 4
    static let previous = 5
    static let changePosition = 24
}
