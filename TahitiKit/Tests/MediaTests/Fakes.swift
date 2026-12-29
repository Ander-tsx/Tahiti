import AppKit
@testable import Media
import os
import TahitiCore
import TahitiUI
import XCTest

@MainActor
final class FakeMediaSource: MediaSource {
    private(set) var isRunning = false
    private(set) var startCount = 0
    private(set) var commands: [MediaCommand] = []
    private var onEvent: (@MainActor (MediaSourceEvent) -> Void)?

    func start(onEvent: @escaping @MainActor (MediaSourceEvent) -> Void) {
        isRunning = true
        startCount += 1
        self.onEvent = onEvent
    }

    func stop() {
        isRunning = false
        onEvent = nil
    }

    func perform(_ command: MediaCommand) { commands.append(command) }
    func send(_ event: MediaSourceEvent) { onEvent?(event) }
}

@MainActor
final class FakeAppDirectory: AppDirectory {
    private(set) var openedIDs: [String] = []
    private let known = ["com.apple.Music": "Music", "com.apple.Safari": "Safari"]

    func app(withID id: String) -> SourceApp? {
        known[id].map { name in
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            let icon = url.map { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSImage()
            return SourceApp(id: id, name: name, icon: icon)
        }
    }

    func runningApps() -> [SourceApp] { known.keys.sorted().compactMap { app(withID: $0) } }
    func open(_ id: String) { openedIDs.append(id) }
}

/// Hands out sessions whose output the test controls. Sessions beyond the scripted ones fail to launch.
final class FakeLauncher: AdapterLaunching {
    struct LaunchFailure: Error {}

    private struct State {
        var launches: [[String]] = []
        var terminations = 0
        var continuations: [AsyncStream<Data>.Continuation] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())
    private let failsToLaunch: Bool
    private let onLaunch: @Sendable (AsyncStream<Data>.Continuation) -> Void

    init(
        failsToLaunch: Bool = false,
        onLaunch: @escaping @Sendable (AsyncStream<Data>.Continuation) -> Void = { _ in }
    ) {
        self.failsToLaunch = failsToLaunch
        self.onLaunch = onLaunch
    }

    var launches: [[String]] { state.withLock { $0.launches } }
    var terminations: Int { state.withLock { $0.terminations } }

    func launch(_ arguments: [String]) throws -> AdapterSession {
        let (output, continuation) = AsyncStream.makeStream(of: Data.self)
        state.withLock {
            $0.launches.append(arguments)
            $0.continuations.append(continuation)
        }
        if failsToLaunch { throw LaunchFailure() }
        onLaunch(continuation)
        return AdapterSession(output: output) { [state] in
            state.withLock { $0.terminations += 1 }
            continuation.finish()
        }
    }
}

enum Sample {
    static func artwork(_ colors: [NSColor] = [.systemTeal, .systemOrange]) throws -> Artwork {
        try XCTUnwrap(Artwork(data: artworkData(colors), id: colors.hashValue))
    }

    static func artworkData(_ colors: [NSColor] = [.systemTeal, .systemOrange]) throws -> Data {
        let image = NSImage(size: NSSize(width: 600, height: 600), flipped: false) { rect in
            NSGradient(colors: colors)?.draw(in: rect, angle: 55)
            NSColor.white.withAlphaComponent(0.85).setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 190, dy: 190).offsetBy(dx: 60, dy: 50)).fill()
            return true
        }
        let bitmap = try XCTUnwrap(image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:)))
        return try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
    }

    static func nowPlaying(
        title: String = "Lagoon",
        sourceID: String? = "com.apple.Music",
        isPlaying: Bool = true,
        duration: TimeInterval? = 214,
        elapsed: TimeInterval = 73,
        artwork: Artwork? = nil
    ) -> NowPlaying {
        NowPlaying(
            track: NowPlaying.Track(title: title, artist: "The Outriggers", album: "South Pacific"),
            sourceID: sourceID,
            artwork: artwork,
            isPlaying: isPlaying,
            duration: duration,
            clock: PlaybackClock(elapsed: elapsed, anchor: .now, rate: isPlaying ? 1 : 0)
        )
    }
}

/// Keeps preferences in memory so tests leave no files behind.
private final class VolatileDefaults: UserDefaults {
    private var values: [String: Any] = [:]

    override func data(forKey key: String) -> Data? { values[key] as? Data }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
}

@MainActor
func makeContext() -> ModuleContext {
    ModuleContext(
        preferences: PreferencesStore(defaults: VolatileDefaults()),
        notices: NoticeCenter(),
        hotKeys: HotKeyCenter(),
        island: IslandState(),
        storageDirectory: FileManager.default.temporaryDirectory
    )
}

@MainActor
func eventually(_ message: String, _ condition: () -> Bool) async throws {
    for _ in 0 ..< 400 {
        if condition() { return }
        try await Task.sleep(for: .milliseconds(5))
    }
    XCTFail("Timed out: \(message)")
}
