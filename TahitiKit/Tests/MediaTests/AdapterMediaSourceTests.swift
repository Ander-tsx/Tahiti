@testable import Media
import XCTest

@MainActor
final class AdapterMediaSourceTests: XCTestCase {
    private nonisolated static let line = Data(
        #"{"type":"data","diff":false,"payload":{"title":"Lagoon","playing":true}}"#
            .utf8
    )

    private var events: [MediaSourceEvent] = []

    func testDeliversEventsFromPartialChunks() async throws {
        let launcher = FakeLauncher { output in
            output.yield(Self.line.prefix(20))
            output.yield(Self.line.dropFirst(20) + Data("\n".utf8))
        }
        let source = AdapterMediaSource(launcher: launcher)
        source.start { self.events.append($0) }
        try await eventually("event") { !self.events.isEmpty }
        guard case let .playing(snapshot) = events.first else { return XCTFail("Unexpected \(events)") }
        XCTAssertEqual(snapshot.track.title, "Lagoon")
        source.stop()
    }

    func testStopTerminatesTheProcessAndSilencesEvents() async throws {
        let launcher = FakeLauncher()
        let source = AdapterMediaSource(launcher: launcher)
        source.start { self.events.append($0) }
        try await eventually("launch") { launcher.launches.count == 1 }
        source.stop()
        XCTAssertGreaterThanOrEqual(launcher.terminations, 1)
        try await Task.sleep(for: .milliseconds(30))
        XCTAssertEqual(events, [])
        XCTAssertEqual(launcher.launches.count, 1)
    }

    func testGivesUpAfterRepeatedFailures() async throws {
        let crashing = FakeLauncher { $0.finish() }
        let missing = FakeLauncher(failsToLaunch: true)
        for launcher in [crashing, missing] {
            events = []
            let source = AdapterMediaSource(launcher: launcher, sleep: { _ in })
            source.start { self.events.append($0) }
            try await eventually("unavailable") { self.events.last == .unavailable }
            XCTAssertEqual(launcher.launches.count, 6)
            source.stop()
        }
    }

    func testRunsCommandsInOrder() async throws {
        let launcher = FakeLauncher { $0.finish() }
        let source = AdapterMediaSource(launcher: launcher, sleep: { _ in try await Task.sleep(for: .seconds(60)) })
        source.start { _ in }
        source.perform(.next)
        source.perform(.seek(12.5))
        source.perform(.togglePlayPause)
        try await eventually("commands") { launcher.launches.count == 4 }
        let commands = launcher.launches.filter { $0.first != "stream" }
        XCTAssertEqual(commands, [["send", "4"], ["seek", "12500000"], ["send", "2"]])
        source.stop()
    }

    func testBackOffDoublesUpToALimitAndResetsAfterAHealthyRun() {
        var policy = RestartPolicy()
        policy.longestDelay = .seconds(5)
        policy.maximumFailures = 5
        let quick = (0 ..< 5).map { _ in policy.delay(afterRunningFor: .zero) }
        XCTAssertEqual(quick, [.seconds(1), .seconds(2), .seconds(4), .seconds(5), nil])
        XCTAssertEqual(policy.delay(afterRunningFor: .seconds(90)), .seconds(1))
    }
}
