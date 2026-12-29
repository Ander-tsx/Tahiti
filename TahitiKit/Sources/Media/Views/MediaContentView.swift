import SwiftUI
import TahitiUI

struct MediaContentView: View {
    let module: MediaModule

    var body: some View {
        Group {
            if module.isUnavailable {
                unavailable
            } else if let nowPlaying = module.nowPlaying {
                NowPlayingView(module: module, nowPlaying: nowPlaying)
            } else {
                IslandEmptyState(
                    symbolName: "music.note",
                    title: "Nothing Playing",
                    message: "Play something in Music, Spotify or your browser to control it here."
                )
            }
        }
        .frame(width: IslandMetrics.contentSize.width, height: IslandMetrics.contentSize.height)
    }

    private var unavailable: some View {
        VStack(spacing: 0) {
            IslandEmptyState(
                symbolName: "exclamationmark.triangle",
                title: "Media Controls Unavailable",
                message: "Tahiti could not connect to the media controls of macOS."
            )
            Button("Try Again", action: module.reconnect)
                .buttonStyle(IslandButtonStyle())
                .padding(.bottom, 24)
        }
    }
}
