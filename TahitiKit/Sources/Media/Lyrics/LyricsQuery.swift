import Foundation

/// What to look up for a track. Videos rarely carry clean names, so theirs are tidied first.
struct LyricsQuery: Hashable, Sendable {
    var title: String
    var artist: String
    var album: String?
    var duration: TimeInterval?

    init?(track: NowPlaying.Track, duration: TimeInterval?) {
        var title = Self.withoutNoise(track.title)
        var artist = Self.withoutChannelSuffix(track.artist ?? "")
        // "Artist - Song" is how videos name both at once.
        let parts = title.components(separatedBy: " - ").map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count == 2, track.album?.isEmpty ?? true, !parts[0].isEmpty, !parts[1].isEmpty {
            (artist, title) = (parts[0], parts[1])
        }
        guard !title.isEmpty, !artist.isEmpty else { return nil }
        self.title = title
        self.artist = artist
        album = track.album.flatMap { $0.isEmpty ? nil : $0 }
        self.duration = duration
    }

    private static func withoutNoise(_ title: String) -> String {
        let noise = #/
            (?i)\s*[(\[][^)\]]*
            (?:official|video|lyric|audio|visuali[sz]er|remaster|letra|\bHD\b|\b4K\b)
            [^)\]]*[)\]]
        /#
        return title.replacing(noise, with: "").trimmingCharacters(in: .whitespaces)
    }

    private static func withoutChannelSuffix(_ artist: String) -> String {
        artist.replacing(/(?i)(?:\s*-\s*topic|\s*vevo)$/, with: "").trimmingCharacters(in: .whitespaces)
    }
}
