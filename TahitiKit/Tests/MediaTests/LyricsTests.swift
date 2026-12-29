@testable import Media
import os
import SwiftUI
import TahitiTestSupport
import TahitiUI
import XCTest

final class FakeLyricsService: LyricsService {
    let queries = OSAllocatedUnfairLock(initialState: [LyricsQuery]())
    let answer: @Sendable (LyricsQuery) throws -> Lyrics?

    init(_ answer: @escaping @Sendable (LyricsQuery) throws -> Lyrics?) { self.answer = answer }

    func lyrics(for query: LyricsQuery) async throws -> Lyrics? {
        queries.withLock { $0.append(query) }
        return try answer(query)
    }
}

@MainActor
final class LyricsTests: XCTestCase {
    private let source = FakeMediaSource()

    private func makeModule(_ service: FakeLyricsService) -> MediaModule {
        let lyrics = LyricsModel(service: service, settleTime: .milliseconds(5))
        let module = MediaModule(context: makeContext(), apps: FakeAppDirectory(), lyrics: lyrics) { [source] in
            source
        }
        module.activate()
        return module
    }

    func testReadsTimedLyrics() {
        let lines = [Lyrics.Line](lrc: "[ar:Someone]\n[00:12.50] Second\n[00:01.00][01:02:25]Twice\n[00:20.000]\n")
        XCTAssertEqual(lines.map(\.start), [1, 12.5, 20, 62.25])
        XCTAssertEqual(lines.map(\.text), ["Twice", "Second", "", "Twice"])
        XCTAssertNil(lines.index(at: 0.5))
        XCTAssertEqual(lines.index(at: 12.5), 1)
        XCTAssertEqual(lines.index(at: 500), 3)
    }

    func testTidiesVideoNames() throws {
        let video = NowPlaying.Track(
            title: "Daft Punk - Around The World (Official Music Video) [HD]",
            artist: "DaftPunkVEVO"
        )
        let query = try XCTUnwrap(LyricsQuery(track: video, duration: 240))
        XCTAssertEqual([query.title, query.artist], ["Around The World", "Daft Punk"])
        let song = NowPlaying.Track(title: "Intro - Part 1 (Live)", artist: "Band", album: "Record")
        XCTAssertEqual(LyricsQuery(track: song, duration: nil)?.title, "Intro - Part 1 (Live)")
        XCTAssertNil(LyricsQuery(track: .init(title: "Untitled recording"), duration: nil))
    }

    func testChoosesARecordingOfTheSameLength() {
        let records: [LRCLibService.Record] = [
            .init(duration: 300, syncedLyrics: "[00:01.00]long"), .init(duration: 200, plainLyrics: "plain"),
            .init(duration: 202, syncedLyrics: "[00:01.00]right"),
        ]
        XCTAssertEqual(LRCLibService.best(of: records, duration: 201), records[2])
        XCTAssertNil(LRCLibService.best(of: records, duration: 100))
    }

    func testAsksTheServiceAndFallsBackToASearch() async throws {
        let urls = OSAllocatedUnfairLock(initialState: [URL]())
        var service = LRCLibService()
        service.fetch = { url in
            urls.withLock { $0.append(url) }
            if url.path.hasSuffix("get") { return (Data(), 404) }
            return (Data(#"[{"duration":214,"syncedLyrics":"[00:01.00]Hi"}]"#.utf8), 200)
        }
        let query = try XCTUnwrap(LyricsQuery(track: .init(title: "A+B & C", artist: "D"), duration: 214))
        let lyrics = try await service.lyrics(for: query)
        XCTAssertEqual(lyrics, .synced([.init(start: 1, text: "Hi")]))
        let asked = urls.withLock { $0 }
        XCTAssertEqual(asked.count, 2)
        XCTAssertTrue(asked[0].query()?.contains("duration=214") ?? false)
        XCTAssertTrue(asked[0].absoluteString.contains("track_name=A%2BB%20%26%20C"), asked[0].absoluteString)
    }

    func testStaysOfflineUntilTurnedOnAndCanBeTurnedOff() async throws {
        let service = FakeLyricsService { _ in
            .synced([.init(start: 0, text: "One"), .init(start: 73.2, text: "Two")])
        }
        let module = makeModule(service)
        source.send(.playing(Sample.nowPlaying()))
        try await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(service.queries.withLock(\.count), 0)
        XCTAssertNil(module.liveActivity?.caption)

        module.settings.showsLyrics = true
        // A slow machine may only see the second line, which comes a moment later.
        try await eventually("lyrics") { module.liveActivity?.caption != nil }
        try await eventually("next line") { module.liveActivity?.caption == "Two" }
        module.settings.showsLyricsWhenClosed = false
        XCTAssertNil(module.liveActivity?.caption)
        module.settings.showsLyricsWhenClosed = true
        source.send(.playing(Sample.nowPlaying(isPlaying: false)))
        XCTAssertNil(module.liveActivity?.caption)

        module.settings.showsLyrics = false
        XCTAssertEqual(module.lyrics.state, .off)
        module.settings.showsLyrics = true
        XCTAssertEqual(module.lyrics.lines.count, 2, "Known songs are not looked up twice")
        XCTAssertEqual(service.queries.withLock(\.count), 1)
    }

    func testSeekingMovesTheLine() async throws {
        let service = FakeLyricsService { _ in .synced([.init(start: 0, text: "One"), .init(start: 150, text: "Two")]) }
        let module = makeModule(service)
        module.settings.showsLyrics = true
        source.send(.playing(Sample.nowPlaying()))
        try await eventually("lyrics") { module.lyrics.currentIndex == 0 }
        module.perform(.seek(160))
        XCTAssertEqual(module.lyrics.currentIndex, 1)
    }

    func testMissingAndFailedLyrics() async throws {
        let service = FakeLyricsService { query in
            if query.title == "Offline" { throw URLError(.notConnectedToInternet) }
            return nil
        }
        let module = makeModule(service)
        module.settings.showsLyrics = true
        source.send(.playing(Sample.nowPlaying()))
        try await eventually("missing") { module.lyrics.state == .missing }
        source.send(.playing(Sample.nowPlaying(title: "Offline")))
        try await eventually("failed") { module.lyrics.state == .failed }
        module.lyrics.retry()
        XCTAssertEqual(module.lyrics.state, .searching)
    }

    func testOldSettingsStillLoad() throws {
        let old = Data(#"{"showsLiveActivity":false,"announcesTrackChanges":true,"ignoredAppIDs":["x"]}"#.utf8)
        let settings = try JSONDecoder().decode(MediaSettings.self, from: old)
        XCTAssertEqual(settings.ignoredAppIDs, ["x"])
        XCTAssertFalse(settings.showsLiveActivity || settings.showsLyrics)
    }

    func testSnapshots() async throws {
        let text = [
            "The tide is coming in",
            "Slowly over the sand",
            "And we stay a little longer than we had planned",
            "",
            "Leave the lights on",
            "Leave the door open",
        ]
        let service = FakeLyricsService { _ in
            .synced(text.enumerated().map { .init(start: 60 + Double($0.offset) * 6, text: $0.element) })
        }
        let module = makeModule(service)
        try source.send(.playing(Sample.nowPlaying(artwork: Sample.artwork())))
        try snapshot(module.makeContentView(), size: IslandMetrics.contentSize, name: "lyrics-off")
        module.settings.showsLyrics = true
        try await eventually("lyrics") { module.lyrics.currentIndex != nil }
        try snapshot(module.makeContentView(), size: IslandMetrics.contentSize, name: "lyrics-on")
        let settings = try XCTUnwrap(module.makeSettingsView())
        try snapshot(
            settings,
            size: CGSize(width: 520, height: 560),
            name: "lyrics-settings",
            background: Color(white: 0.15)
        )
    }
}
