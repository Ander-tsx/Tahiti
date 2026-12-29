import Observation
import SwiftUI
import TahitiCore
import TahitiUI

@MainActor
@Observable
public final class MediaModule: IslandModule {
    private static let settingsKey = "media.settings"

    public let descriptor = ModuleDescriptor(
        id: "media",
        title: String(localized: "Now Playing"),
        summary: String(localized: "Music and video controls, with optional lyrics."),
        symbolName: "play.circle.fill"
    )

    private(set) var nowPlaying: NowPlaying?
    private(set) var sourceApp: SourceApp?
    private(set) var isUnavailable = false
    private(set) var isActivityVisible = false
    var settings: MediaSettings {
        didSet {
            guard settings != oldValue else { return }
            context.preferences.save(settings, for: Self.settingsKey)
            if settings.ignoredAppIDs != oldValue.ignoredAppIDs { refresh(announcing: false) }
            updateLyrics()
        }
    }

    let lyrics: LyricsModel
    @ObservationIgnored let apps: any AppDirectory
    @ObservationIgnored private let context: ModuleContext
    @ObservationIgnored private let makeSource: @MainActor () -> (any MediaSource)?
    @ObservationIgnored private let activityLinger: Duration
    @ObservationIgnored private let seekGrace: Duration
    @ObservationIgnored private var source: (any MediaSource)?
    @ObservationIgnored private var latest: NowPlaying?
    @ObservationIgnored private var hasReceivedEvent = false
    @ObservationIgnored private var activityExpiry: Task<Void, Never>?
    @ObservationIgnored private var seekExpiry: Task<Void, Never>?

    public convenience init(context: ModuleContext) {
        self.init(context: context, apps: WorkspaceAppDirectory()) {
            PerlAdapterLauncher(frameworksDirectory: Bundle.main.privateFrameworksURL)
                .map { AdapterMediaSource(launcher: $0) }
        }
    }

    init(
        context: ModuleContext,
        apps: any AppDirectory,
        lyrics: LyricsModel = LyricsModel(service: LRCLibService()),
        activityLinger: Duration = .seconds(30),
        seekGrace: Duration = .seconds(2),
        makeSource: @escaping @MainActor () -> (any MediaSource)?
    ) {
        self.context = context
        self.apps = apps
        self.lyrics = lyrics
        self.activityLinger = activityLinger
        self.seekGrace = seekGrace
        self.makeSource = makeSource
        settings = context.preferences.load(for: Self.settingsKey) ?? MediaSettings()
    }

    public var liveActivity: LiveActivity? {
        guard settings.showsLiveActivity, isActivityVisible, let nowPlaying else { return nil }
        let caption = settings.showsLyricsWhenClosed ? lyrics.caption : nil
        return LiveActivity(priority: .ongoing, caption: caption) {
            ActivityArtwork(nowPlaying: nowPlaying, fallbackIcon: sourceApp?.icon)
        } trailing: {
            EqualizerView(
                isPlaying: nowPlaying.isPlaying,
                tint: nowPlaying.artwork?.tint ?? .neutral
            )
        }
    }

    public func activate() {
        guard source == nil else { return }
        connect()
    }

    public func deactivate() {
        source?.stop()
        source = nil
        latest = nil
        hasReceivedEvent = false
        isUnavailable = false
        refresh(announcing: false)
    }

    public var contentHeight: CGFloat {
        if isUnavailable { return IslandMetrics.promptHeight }
        if nowPlaying == nil { return IslandMetrics.messageHeight }
        // Lyrics read better with more lines in sight.
        if settings.showsLyrics, case .found = lyrics.state { return 220 }
        return IslandMetrics.contentSize.height
    }

    public var widgetSizes: [WidgetSize] { [.large, .medium, .small, .tall] }

    public func makeWidget(_ size: WidgetSize) -> AnyView {
        AnyView(MediaWidget(module: self, size: size))
    }

    public func makeContentView() -> AnyView {
        AnyView(MediaContentView(module: self))
    }

    public func makeSettingsView() -> AnyView? {
        AnyView(MediaSettingsView(module: self))
    }

    func reconnect() {
        source?.stop()
        source = nil
        connect()
    }

    func perform(_ command: MediaCommand) {
        guard let nowPlaying else { return }
        if case let .seek(position) = command {
            showSeek(to: position, in: nowPlaying)
        }
        source?.perform(command)
    }

    func openSourceApp() {
        guard let sourceApp else { return }
        apps.open(sourceApp.id)
        context.island.collapse()
    }

    func setScrubbing(_ isScrubbing: Bool) {
        context.island.isPinned = isScrubbing
    }

    private func connect() {
        source = makeSource()
        isUnavailable = source == nil
        hasReceivedEvent = false
        source?.start { [weak self] event in
            self?.receive(event)
        }
    }

    private func receive(_ event: MediaSourceEvent) {
        switch event {
        case let .playing(snapshot): latest = snapshot
        case .nothingPlaying: latest = nil
        case .unavailable:
            latest = nil
            isUnavailable = true
        }
        refresh(announcing: hasReceivedEvent)
        hasReceivedEvent = true
    }

    private func refresh(announcing isAnnouncing: Bool) {
        seekExpiry?.cancel()
        let previous = nowPlaying
        nowPlaying = latest.flatMap { isIgnored($0) ? nil : $0 }
        if nowPlaying?.sourceID != sourceApp?.id {
            sourceApp = nowPlaying?.sourceID.flatMap { apps.app(withID: $0) }
        }
        updateLyrics()
        updateActivity(wasPlaying: previous?.isPlaying ?? false)
        if isAnnouncing, let nowPlaying, nowPlaying.track != previous?.track { announce(nowPlaying) }
    }

    private func updateLyrics() {
        lyrics.update(nowPlaying, isOn: settings.showsLyrics)
    }

    private func isIgnored(_ snapshot: NowPlaying) -> Bool {
        snapshot.sourceID.map(settings.ignoredAppIDs.contains) ?? false
    }

    private func updateActivity(wasPlaying: Bool) {
        guard let nowPlaying, !nowPlaying.isPlaying else {
            activityExpiry?.cancel()
            isActivityVisible = nowPlaying != nil
            return
        }
        guard wasPlaying else { return }
        activityExpiry?.cancel()
        activityExpiry = Task { [weak self, activityLinger] in
            try? await Task.sleep(for: activityLinger)
            guard !Task.isCancelled else { return }
            self?.isActivityVisible = false
        }
    }

    private func announce(_ snapshot: NowPlaying) {
        guard settings.announcesTrackChanges, snapshot.isPlaying, !context.island.isExpanded else { return }
        context.notices.post(Notice(
            symbolName: "music.note",
            title: snapshot.track.title,
            detail: snapshot.track.artist,
            replacementKey: "media.track"
        ))
    }

    /// Moves the playhead at once, and back if the player ignores the request.
    private func showSeek(to position: TimeInterval, in snapshot: NowPlaying) {
        nowPlaying?.clock = PlaybackClock(elapsed: position, anchor: .now, rate: snapshot.clock.rate)
        updateLyrics()
        seekExpiry?.cancel()
        seekExpiry = Task { [weak self, seekGrace] in
            try? await Task.sleep(for: seekGrace)
            guard !Task.isCancelled else { return }
            self?.refresh(announcing: false)
        }
    }
}
