import SwiftUI
import TahitiUI

struct MediaWidget: View {
    let module: MediaModule
    let size: WidgetSize

    var body: some View {
        if let nowPlaying = module.nowPlaying {
            content(nowPlaying)
                .background { glow(nowPlaying) }
                .animation(IslandMotion.content, value: nowPlaying.track)
                .animation(IslandMotion.content, value: nowPlaying.artwork)
        } else {
            WidgetMessage(symbolName: "music.note", title: "Nothing Playing")
        }
    }

    @ViewBuilder private func content(_ nowPlaying: NowPlaying) -> some View {
        switch size {
        case .small: small(nowPlaying)
        case .medium: medium(nowPlaying)
        case .tall: tall(nowPlaying)
        case .large: large(nowPlaying)
        }
    }

    /// The cover fills the widget, darkened where the text is.
    private func small(_ nowPlaying: NowPlaying) -> some View {
        HStack(alignment: .bottom, spacing: 4) {
            titles(nowPlaying, size: 12)
            Spacer(minLength: 0)
            controls(nowPlaying, scale: 0.62, showsSkip: false)
        }
        .padding(.leading, 11)
        .padding([.trailing, .bottom], 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .background {
            if let artwork = nowPlaying.artwork {
                Color.clear.overlay { Image(decorative: artwork.image, scale: 1).resizable().scaledToFill() }
                    .overlay {
                        LinearGradient(
                            colors: [.black.opacity(0.1), .black.opacity(0.82)], startPoint: .top, endPoint: .bottom
                        )
                    }
                    .clipped()
            }
        }
    }

    private func medium(_ nowPlaying: NowPlaying) -> some View {
        HStack(spacing: 11) {
            cover(nowPlaying, side: 62)
            VStack(alignment: .leading, spacing: 0) {
                titles(nowPlaying, size: 13)
                Spacer(minLength: 0)
                controls(nowPlaying, scale: 0.65)
                    .padding(.leading, -7)
            }
        }
        .widgetPadding()
    }

    private func tall(_ nowPlaying: NowPlaying) -> some View {
        VStack(spacing: 0) {
            cover(nowPlaying, side: 88)
            Spacer(minLength: 0)
            titles(nowPlaying, size: 12, alignment: .center)
            Spacer(minLength: 0)
            controls(nowPlaying, scale: 0.65)
        }
        .widgetPadding(alignment: .center)
    }

    private func large(_ nowPlaying: NowPlaying) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                cover(nowPlaying, side: 72)
                titles(nowPlaying, size: 14, titleLines: 2)
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            PlaybackProgress(
                nowPlaying: nowPlaying, onScrubbing: module.setScrubbing, onSeek: { module.perform(.seek($0)) }
            )
            controls(nowPlaying, scale: 0.86)
        }
        .widgetPadding()
    }

    private func cover(_ nowPlaying: NowPlaying, side: CGFloat) -> some View {
        ArtworkButton(
            artwork: nowPlaying.artwork, sourceApp: module.sourceApp, side: side, radius: 10,
            action: module.openSourceApp
        )
    }

    private func titles(
        _ nowPlaying: NowPlaying, size: CGFloat, titleLines: Int = 1, alignment: HorizontalAlignment = .leading
    ) -> some View {
        VStack(alignment: alignment, spacing: 1) {
            Text(verbatim: nowPlaying.track.title)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(IslandPalette.primary)
                .lineLimit(titleLines)
            if let artist = nowPlaying.track.artist {
                Text(verbatim: artist)
                    .font(.system(size: size - 2))
                    .foregroundStyle(IslandPalette.secondary)
                    .lineLimit(1)
            }
        }
        .help(nowPlaying.track.title)
    }

    private func controls(_ nowPlaying: NowPlaying, scale: CGFloat, showsSkip: Bool = true) -> some View {
        TransportControls(nowPlaying: nowPlaying, scale: scale, showsSkip: showsSkip, perform: module.perform)
    }

    private func glow(_ nowPlaying: NowPlaying) -> some View {
        let tint = nowPlaying.artwork?.tint.color ?? .clear
        return LinearGradient(
            colors: [tint.opacity(0.3), tint.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }
}
