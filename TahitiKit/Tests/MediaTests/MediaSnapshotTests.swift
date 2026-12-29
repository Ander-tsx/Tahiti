import AppKit
@testable import Media
import SwiftUI
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
final class MediaSnapshotTests: XCTestCase {
    private let source = FakeMediaSource()

    func testContentStates() throws {
        let module = makeModule()
        try render(module, name: "empty")
        try snapshotFitted(module, name: "media-empty")

        try source.send(.playing(Sample.nowPlaying(artwork: Sample.artwork())))
        try render(module, name: "playing")
        try snapshotWidgets(module, name: "media")
        try renderActivity(module, name: "activity-playing")

        var paused = try Sample.nowPlaying(
            title: "A Remarkably Long Title That Cannot Possibly Fit in the Space It Has Been Given (Live)",
            sourceID: "com.apple.Safari",
            isPlaying: false,
            duration: 5400,
            artwork: Sample.artwork([.systemPurple, .systemPink])
        )
        paused.controls = [.playPause, .seek]
        source.send(.playing(paused))
        try render(module, name: "paused-long")
        try renderActivity(module, name: "activity-paused")

        source.send(.playing(Sample.nowPlaying(duration: nil)))
        try render(module, name: "live-no-artwork")
        try snapshotWidgets(module, name: "media-plain")

        source.send(.unavailable)
        try render(module, name: "unavailable")
    }

    func testSettings() throws {
        let module = makeModule()
        module.settings.ignoredAppIDs = ["com.apple.Safari", "com.example.removed"]
        let view = try XCTUnwrap(module.makeSettingsView())
        try snapshot(view, size: CGSize(width: 480, height: 420), name: "settings", background: Color(white: 0.15))
    }

    private func makeModule() -> MediaModule {
        let module = MediaModule(context: makeContext(), apps: FakeAppDirectory()) { [source] in
            source
        }
        module.activate()
        return module
    }

    private func render(_ module: MediaModule, name: String) throws {
        try snapshot(module.makeContentView(), size: IslandMetrics.contentSize, name: name)
    }

    private func renderActivity(_ module: MediaModule, name: String) throws {
        let activity = try XCTUnwrap(module.liveActivity)
        let view = HStack {
            activity.leading
            Spacer()
            activity.trailing
        }
        .padding(.horizontal, 10)
        try snapshot(view, size: CGSize(width: 240, height: 32), name: name)
    }
}
