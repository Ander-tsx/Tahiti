@testable import Media
import TahitiUI
import XCTest

@MainActor
final class MediaModuleTests: XCTestCase {
    private let source = FakeMediaSource()
    private let apps = FakeAppDirectory()

    func testDoesNothingUntilActivatedAndReleasesOnDeactivate() throws {
        let module = try makeModule()
        XCTAssertFalse(source.isRunning)
        module.activate()
        module.activate()
        XCTAssertEqual(source.startCount, 1)
        source.send(.playing(Sample.nowPlaying()))
        XCTAssertNotNil(module.liveActivity)
        module.deactivate()
        XCTAssertFalse(source.isRunning)
        XCTAssertNil(module.nowPlaying)
        XCTAssertNil(module.liveActivity)
    }

    func testMissingAdapterIsUnavailable() throws {
        let module = try MediaModule(context: makeContext(suite: #function), apps: apps) { nil }
        XCTAssertFalse(module.isUnavailable)
        module.activate()
        XCTAssertTrue(module.isUnavailable)
    }

    func testReconnectRecoversFromFailure() throws {
        let module = try makeModule()
        module.activate()
        source.send(.unavailable)
        XCTAssertTrue(module.isUnavailable)
        module.reconnect()
        XCTAssertFalse(module.isUnavailable)
        XCTAssertEqual(source.startCount, 2)
    }

    func testActivityLingersAfterPausing() async throws {
        let module = try makeModule(activityLinger: .milliseconds(40))
        module.activate()
        source.send(.playing(Sample.nowPlaying(isPlaying: false)))
        XCTAssertNil(module.liveActivity)
        source.send(.playing(Sample.nowPlaying()))
        source.send(.playing(Sample.nowPlaying(isPlaying: false)))
        XCTAssertNotNil(module.liveActivity)
        try await eventually("activity hides") { module.liveActivity == nil }
        XCTAssertNotNil(module.nowPlaying)
    }

    func testResumingKeepsTheActivity() async throws {
        let module = try makeModule(activityLinger: .milliseconds(20))
        module.activate()
        source.send(.playing(Sample.nowPlaying()))
        source.send(.playing(Sample.nowPlaying(isPlaying: false)))
        source.send(.playing(Sample.nowPlaying()))
        try await Task.sleep(for: .milliseconds(60))
        XCTAssertNotNil(module.liveActivity)
    }

    func testIgnoredAppsAreHiddenAndRemembered() throws {
        let context = try makeContext(suite: #function)
        let module = makeModule(context: context)
        module.activate()
        source.send(.playing(Sample.nowPlaying()))
        module.settings.ignoredAppIDs = ["com.apple.Music"]
        XCTAssertNil(module.nowPlaying)
        module.perform(.togglePlayPause)
        XCTAssertEqual(source.commands, [])
        XCTAssertEqual(makeModule(context: context).settings, module.settings)
        module.settings.ignoredAppIDs = []
        XCTAssertNotNil(module.nowPlaying)
    }

    func testSeekMovesAtOnceAndRevertsWhenIgnored() async throws {
        let module = try makeModule(seekGrace: .milliseconds(40))
        module.activate()
        source.send(.playing(Sample.nowPlaying(isPlaying: false, elapsed: 10)))
        module.perform(.seek(100))
        XCTAssertEqual(source.commands, [.seek(100)])
        XCTAssertEqual(module.nowPlaying?.clock.elapsed, 100)
        try await eventually("revert") { module.nowPlaying?.clock.elapsed == 10 }
    }

    func testAnnouncesOnlyLaterTrackChanges() throws {
        let context = try makeContext(suite: #function)
        let module = makeModule(context: context)
        module.settings.announcesTrackChanges = true
        module.activate()
        source.send(.playing(Sample.nowPlaying()))
        XCTAssertNil(context.notices.current)
        source.send(.playing(Sample.nowPlaying(elapsed: 90)))
        XCTAssertNil(context.notices.current)
        source.send(.playing(Sample.nowPlaying(title: "Papeete")))
        XCTAssertEqual(context.notices.current?.title, "Papeete")
    }

    func testOpeningTheSourceAppCollapsesTheIsland() throws {
        let context = try makeContext(suite: #function)
        let module = makeModule(context: context)
        module.activate()
        context.island.expand()
        source.send(.playing(Sample.nowPlaying()))
        module.openSourceApp()
        XCTAssertEqual(apps.openedIDs, ["com.apple.Music"])
        XCTAssertFalse(context.island.isExpanded)
    }

    private func makeModule(
        activityLinger: Duration = .seconds(30),
        seekGrace: Duration = .seconds(2),
        suite: String = #function
    ) throws -> MediaModule {
        try makeModule(context: makeContext(suite: suite), activityLinger: activityLinger, seekGrace: seekGrace)
    }

    private func makeModule(
        context: ModuleContext,
        activityLinger: Duration = .seconds(30),
        seekGrace: Duration = .seconds(2)
    ) -> MediaModule {
        MediaModule(context: context, apps: apps, activityLinger: activityLinger, seekGrace: seekGrace) { [source] in
            source
        }
    }
}
