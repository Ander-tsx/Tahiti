import Foundation

protocol LyricsService: Sendable {
    /// Nil when nobody has written down the lyrics of the song.
    func lyrics(for query: LyricsQuery) async throws -> Lyrics?
}

/// LRCLIB, a free and open lyrics database. It needs no account and receives only the song's details.
struct LRCLibService: LyricsService {
    struct Record: Decodable, Equatable {
        var duration: Double?
        var instrumental: Bool?
        var plainLyrics: String?
        var syncedLyrics: String?
    }

    private static let host = "https://lrclib.net/api/"
    private static let tolerance: TimeInterval = 4
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.httpAdditionalHeaders = ["User-Agent": "Tahiti (https://tahiti.kyloo.com.mx)"]
        return URLSession(configuration: configuration)
    }()

    var fetch: @Sendable (URL) async throws -> (Data, Int) = { url in
        let (data, response) = try await session.data(from: url)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }

    func lyrics(for query: LyricsQuery) async throws -> Lyrics? {
        let names = [
            URLQueryItem(name: "track_name", value: query.title),
            .init(name: "artist_name", value: query.artist),
        ]
        var exact = names
        if let album = query.album { exact.append(.init(name: "album_name", value: album)) }
        if let duration = query
            .duration { exact.append(.init(name: "duration", value: String(Int(duration.rounded())))) }
        let match: Record? = try await get("get", exact)
        if let match, match.syncedLyrics != nil || match.instrumental == true { return match.lyrics }
        let candidates: [Record] = try await get("search", names) ?? []
        return Self.best(of: candidates, duration: query.duration)?.lyrics ?? match?.lyrics
    }

    /// Timed lyrics only fit a recording of the same length.
    static func best(of records: [Record], duration: TimeInterval?) -> Record? {
        let fitting = records.filter { record in
            guard let duration, let other = record.duration else { return true }
            return abs(duration - other) <= tolerance
        }
        return fitting.first { $0.syncedLyrics != nil } ?? fitting.first { $0.plainLyrics != nil }
    }

    private func get<Value: Decodable>(_ path: String, _ items: [URLQueryItem]) async throws -> Value? {
        var components = URLComponents(string: Self.host + path)
        components?.queryItems = items
        // A plus sign means a space to most servers, but URLComponents leaves it as it is.
        let encoded = components?.percentEncodedQuery?.replacing("+", with: "%2B")
        components?.percentEncodedQuery = encoded
        guard let url = components?.url else { throw URLError(.badURL) }
        let (data, status) = try await fetch(url)
        if status == 404 { return nil }
        guard status == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Value.self, from: data)
    }
}

extension LRCLibService.Record {
    var lyrics: Lyrics? {
        if instrumental == true { return .instrumental }
        if let lines = syncedLyrics.map([Lyrics.Line].init(lrc:)), !lines.isEmpty { return .synced(lines) }
        return plainLyrics.flatMap { $0.isEmpty ? nil : .plain($0) }
    }
}
