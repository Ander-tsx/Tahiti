import Foundation
import Observation

/// Finds the lyrics of the current song and follows them. Does nothing, and connects to nothing, while turned off.
@MainActor
@Observable
final class LyricsModel {
    enum State: Equatable {
        case off, searching, missing, failed
        case found(Lyrics)
    }

    private(set) var state = State.off
    /// Index of the line being sung, for timed lyrics.
    private(set) var currentIndex: Int?

    @ObservationIgnored private let service: any LyricsService
    @ObservationIgnored private let settleTime: Duration
    @ObservationIgnored private var track: NowPlaying.Track?
    @ObservationIgnored private var nowPlaying: NowPlaying?
    @ObservationIgnored private var search: Task<Void, Never>?
    @ObservationIgnored private var follow: Task<Void, Never>?
    @ObservationIgnored private var cache: [NowPlaying.Track: State] = [:]

    init(service: any LyricsService, settleTime: Duration = .milliseconds(500)) {
        self.service = service
        self.settleTime = settleTime
    }

    var lines: [Lyrics.Line] {
        if case let .found(.synced(lines)) = state { lines } else { [] }
    }

    /// The line to show under the closed island, or nil when there is nothing to follow.
    var caption: String? {
        guard nowPlaying?.isPlaying == true, !lines.isEmpty else { return nil }
        let text = currentIndex.map { lines[$0].text } ?? ""
        return text.isEmpty ? "♪" : text
    }

    /// Call whenever the song, its position or the setting changes.
    func update(_ nowPlaying: NowPlaying?, isOn: Bool) {
        self.nowPlaying = isOn ? nowPlaying : nil
        guard isOn, let nowPlaying else {
            track = nil
            search?.cancel()
            state = .off
            return followSong()
        }
        if nowPlaying.track != track {
            track = nowPlaying.track
            find()
        }
        followSong()
    }

    func retry() {
        guard let track else { return }
        cache[track] = nil
        find()
    }

    private func find() {
        search?.cancel()
        guard let track else { return }
        if let known = cache[track] {
            state = known
            return
        }
        state = .searching
        search = Task { [weak self, service, settleTime] in
            // Players report the title first and the length a moment later.
            try? await Task.sleep(for: settleTime)
            guard !Task.isCancelled, let duration = self?.nowPlaying.map(\.duration) else { return }
            let result: State
            do {
                let query = LyricsQuery(track: track, duration: duration)
                let lyrics = if let query { try await service.lyrics(for: query) } else { Lyrics?.none }
                result = lyrics.map(State.found) ?? .missing
            } catch {
                result = .failed
            }
            guard !Task.isCancelled, let self else { return }
            if result != .failed { cache[track] = result }
            state = result
            followSong()
        }
    }

    /// Sleeps from one line to the next instead of polling the position.
    private func followSong() {
        follow?.cancel()
        let lines = lines
        guard let nowPlaying, !lines.isEmpty else {
            currentIndex = nil
            return
        }
        let position = nowPlaying.clock.position(at: .now, duration: nil)
        // The margin keeps a wake-up a hair early from finding the same line again.
        let index = lines.index(at: position + 0.05)
        if index != currentIndex { currentIndex = index }
        let next = (index ?? -1) + 1
        guard nowPlaying.clock.rate > 0, lines.indices.contains(next) else { return }
        let delay = (lines[next].start - position) / nowPlaying.clock.rate
        follow = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(delay, 0.02)))
            guard !Task.isCancelled else { return }
            self?.followSong()
        }
    }
}
