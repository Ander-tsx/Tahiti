import SwiftUI
import TahitiUI

struct NowPlayingView: View {
    private static let artworkSide: CGFloat = 152
    private static let margin: CGFloat = 16

    let module: MediaModule
    let nowPlaying: NowPlaying

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 20) {
            ArtworkButton(
                artwork: nowPlaying.artwork,
                sourceApp: module.sourceApp,
                side: Self.artworkSide,
                action: module.openSourceApp
            )
            VStack(alignment: .leading, spacing: 0) {
                header
                Spacer(minLength: 0)
                PlaybackProgress(
                    nowPlaying: nowPlaying,
                    onScrubbing: module.setScrubbing,
                    onSeek: { module.perform(.seek($0)) }
                )
                TransportControls(nowPlaying: nowPlaying, perform: module.perform)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(Self.margin)
        .background(alignment: .leading) { glow }
        .animation(reduceMotion ? nil : IslandMotion.content, value: nowPlaying.track)
        .animation(reduceMotion ? nil : IslandMotion.content, value: nowPlaying.artwork)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let app = module.sourceApp {
                HStack(spacing: 4) {
                    Image(nsImage: app.icon)
                        .resizable()
                        .frame(width: 14, height: 14)
                    Text(app.name)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(IslandPalette.secondary)
                }
                .padding(.bottom, 3)
                .accessibilityElement(children: .combine)
            }
            Text(nowPlaying.track.title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(IslandPalette.primary)
                .help(nowPlaying.track.title)
            if let subtitle = nowPlaying.track.subtitle {
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(IslandPalette.secondary)
                    .help(subtitle)
            }
        }
        .lineLimit(1)
        .contentTransition(.opacity)
    }

    /// Fades to pure black before the edges so the island keeps its outline.
    private var glow: some View {
        let tint = nowPlaying.artwork?.tint.color ?? .clear
        return RadialGradient(
            colors: [tint.opacity(0.34), tint.opacity(0.12), .clear],
            center: .center,
            startRadius: 40,
            endRadius: 260
        )
        .frame(width: 520, height: 300)
        .offset(x: Self.margin + Self.artworkSide / 2 - 260)
        .mask {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: 0.3),
                    .init(color: .black, location: 0.7),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: IslandMetrics.contentSize.height)
        }
        .frame(width: IslandMetrics.contentSize.width, alignment: .leading)
        .mask {
            LinearGradient(
                stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.04)],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension NowPlaying.Track {
    var subtitle: String? {
        let parts = [artist, album].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " — ")
    }
}
