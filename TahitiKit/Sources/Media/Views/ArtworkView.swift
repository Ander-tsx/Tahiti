import SwiftUI
import TahitiUI

struct ArtworkView: View {
    let artwork: Artwork?
    let fallbackIcon: NSImage?
    let side: CGFloat
    let radius: CGFloat

    var body: some View {
        ZStack {
            if let artwork {
                Image(decorative: artwork.image, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .transition(.opacity)
                    .id(artwork.id)
            } else {
                IslandPalette.fill
                placeholder
            }
        }
        .frame(width: side, height: side)
        .clipShape(.rect(cornerRadius: radius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(IslandPalette.hairline, lineWidth: 0.5)
        }
    }

    @ViewBuilder
    private var placeholder: some View {
        if let fallbackIcon {
            Image(nsImage: fallbackIcon)
                .resizable()
                .frame(width: side * 0.6, height: side * 0.6)
        } else {
            Image(systemName: "music.note")
                .font(.system(size: side * 0.36, weight: .light))
                .foregroundStyle(IslandPalette.tertiary)
        }
    }
}

struct ArtworkButton: View {
    let artwork: Artwork?
    let sourceApp: SourceApp?
    let side: CGFloat
    var radius = IslandMetrics.cardRadius
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        if let sourceApp {
            Button(action: action) { cover }
                .buttonStyle(ArtworkButtonStyle(isHovered: isHovered))
                .onHover { isHovered = $0 }
                .help("Open \(sourceApp.name)")
                .accessibilityLabel("Open \(sourceApp.name)")
        } else {
            cover.accessibilityHidden(true)
        }
    }

    private var cover: some View {
        ArtworkView(artwork: artwork, fallbackIcon: sourceApp?.icon, side: side, radius: radius)
    }
}

private struct ArtworkButtonStyle: ButtonStyle {
    let isHovered: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(isHovered ? 0.06 : 0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(IslandMotion.press, value: configuration.isPressed)
            .animation(IslandMotion.press, value: isHovered)
    }
}

struct ActivityArtwork: View {
    let nowPlaying: NowPlaying
    let fallbackIcon: NSImage?

    var body: some View {
        ArtworkView(artwork: nowPlaying.artwork, fallbackIcon: fallbackIcon, side: 18, radius: 9)
            .accessibilityElement()
            .accessibilityLabel(nowPlaying.track.title)
    }
}
