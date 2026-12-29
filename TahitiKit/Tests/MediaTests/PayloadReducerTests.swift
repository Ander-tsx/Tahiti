import AppKit
@testable import Media
import XCTest

final class PayloadReducerTests: XCTestCase {
    private struct UnexpectedEvent: Error {
        let event: MediaSourceEvent?
    }

    private let start = Date(timeIntervalSince1970: 1000)
    private let full = """
    {"type":"data","diff":false,"payload":{"title":"Lagoon","artist":"The Outriggers","album":"",\
    "bundleIdentifier":"com.apple.WebKit.GPU","parentApplicationBundleIdentifier":"com.apple.Safari",\
    "playing":true,"playbackRate":1,"durationMicros":200000000,"elapsedTimeMicros":10000000,\
    "timestampEpochMicros":1000000000,"supportedCommands":[{"id":2,"enabled":true},{"id":4,"enabled":false},\
    {"id":24,"enabled":true}]}}
    """

    func testReadsFullPayload() throws {
        var reducer = PayloadReducer()
        let snapshot = try playing(reducer.apply(Data(full.utf8), now: start))
        XCTAssertEqual(snapshot.track, .init(title: "Lagoon", artist: "The Outriggers", album: nil))
        XCTAssertEqual(snapshot.sourceID, "com.apple.Safari")
        XCTAssertEqual(snapshot.duration, 200)
        XCTAssertTrue(snapshot.isPlaying)
        XCTAssertEqual(snapshot.controls, [.playPause, .seek])
        XCTAssertEqual(snapshot.clock.position(at: start + 5, duration: 200), 15)
    }

    func testDiffChangesOnlyItsKeysAndNullRemoves() throws {
        var reducer = PayloadReducer()
        _ = reducer.apply(Data(full.utf8), now: start)
        let snapshot = try playing(apply(#"{"album":"Blue","artist":null}"#, diff: true, to: &reducer))
        XCTAssertEqual(snapshot.track, .init(title: "Lagoon", artist: nil, album: "Blue"))
        XCTAssertEqual(snapshot.duration, 200)
    }

    func testPauseWithoutNewPositionFreezesWhereItWas() throws {
        var reducer = PayloadReducer()
        _ = reducer.apply(Data(full.utf8), now: start)
        let paused = try playing(apply(#"{"playing":false}"#, diff: true, to: &reducer, now: start + 20))
        XCTAssertEqual(paused.clock.position(at: start + 500, duration: 200), 30)
        let resumed = try playing(apply(#"{"playing":true}"#, diff: true, to: &reducer, now: start + 600))
        XCTAssertEqual(resumed.clock.position(at: start + 601, duration: 200), 31)
    }

    func testReportedPositionWinsOverEstimate() throws {
        var reducer = PayloadReducer()
        _ = reducer.apply(Data(full.utf8), now: start)
        let update = #"{"elapsedTimeMicros":90000000,"timestampEpochMicros":1020000000}"#
        let snapshot = try playing(apply(update, diff: true, to: &reducer, now: start + 21))
        XCTAssertEqual(snapshot.clock.position(at: start + 21, duration: 200), 91)
    }

    func testIgnoresUnusableLines() {
        var reducer = PayloadReducer()
        _ = reducer.apply(Data(full.utf8), now: start)
        for line in [
            "",
            "null",
            "[]",
            "{\"type\":\"data\",",
            "not json",
            #"{"type":"other","payload":{}}"#,
            #"{"type":"data","diff":true,"payload":null}"#,
        ] {
            XCTAssertNil(reducer.apply(Data(line.utf8), now: start), line)
        }
        XCTAssertNoThrow(try playing(apply("{}", diff: true, to: &reducer)))
    }

    func testEmptyOrNullPayloadMeansNothingPlaying() {
        var reducer = PayloadReducer()
        for payload in ["{}", "null", #"{"title":null,"playing":true}"#, #"{"title":"  "}"#] {
            _ = reducer.apply(Data(full.utf8), now: start)
            XCTAssertEqual(apply(payload, diff: false, to: &reducer), .nothingPlaying, payload)
        }
        XCTAssertEqual(apply(#"{"album":"Blue"}"#, diff: true, to: &reducer), .nothingPlaying)
    }

    func testArtworkSurvivesUnrelatedDiffsAndClearsWithTrack() throws {
        var reducer = PayloadReducer()
        _ = reducer.apply(Data(full.utf8), now: start)
        let encoded = try Sample.artworkData().base64EncodedString()
        let loaded = try playing(apply(#"{"artworkData":"\#(encoded)"}"#, diff: true, to: &reducer))
        XCTAssertEqual(loaded.artwork?.image.width, Artwork.maximumPixelSize)
        XCTAssertEqual(try playing(apply(#"{"playing":false}"#, diff: true, to: &reducer)).artwork, loaded.artwork)
        XCTAssertNil(try playing(reducer.apply(Data(full.utf8), now: start)).artwork)
    }

    func testBrokenArtworkIsDropped() throws {
        var reducer = PayloadReducer()
        _ = reducer.apply(Data(full.utf8), now: start)
        XCTAssertNil(try playing(apply(#"{"artworkData":"AAAA"}"#, diff: true, to: &reducer)).artwork)
    }

    func testLiveStreamHasNoDurationAndCannotSeek() throws {
        var reducer = PayloadReducer()
        let snapshot = try playing(apply(#"{"title":"Radio","playing":true,"durationMicros":0}"#, to: &reducer))
        XCTAssertNil(snapshot.duration)
        XCTAssertEqual(snapshot.controls, [.playPause, .next, .previous])
    }

    func testTintFollowsTheDominantHue() throws {
        let tint = try Sample.artwork([.systemRed, .systemRed]).tint
        XCTAssertTrue(tint.hue < 0.08 || tint.hue > 0.92)
        XCTAssertEqual(try Sample.artwork([.gray, .black]).tint, .neutral)
    }

    private func apply(
        _ payload: String,
        diff: Bool = false,
        to reducer: inout PayloadReducer,
        now: Date? = nil
    ) -> MediaSourceEvent? {
        reducer.apply(Data(#"{"type":"data","diff":\#(diff),"payload":\#(payload)}"#.utf8), now: now ?? start)
    }

    private func playing(_ event: MediaSourceEvent?) throws -> NowPlaying {
        guard case let .playing(snapshot) = event else {
            throw UnexpectedEvent(event: event)
        }
        return snapshot
    }
}
