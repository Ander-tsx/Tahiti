import SwiftUI
import TahitiUI

/// Scrubber and time labels. Streams without a duration only show that they are live.
struct PlaybackProgress: View {
    let nowPlaying: NowPlaying
    let onScrubbing: (Bool) -> Void
    let onSeek: (TimeInterval) -> Void

    @State private var scrubbedPosition: TimeInterval?

    var body: some View {
        if let duration = nowPlaying.duration {
            TimelineView(PlaybackSchedule(clock: nowPlaying.clock, duration: duration)) { timeline in
                content(position: nowPlaying.clock.position(at: timeline.date, duration: duration), duration: duration)
            }
            .onDisappear {
                if scrubbedPosition != nil { onScrubbing(false) }
            }
        } else {
            Label("Live", systemImage: "dot.radiowaves.left.and.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(IslandPalette.secondary)
        }
    }

    private func content(position: TimeInterval, duration: TimeInterval) -> some View {
        let shown = scrubbedPosition ?? position
        return VStack(spacing: 1) {
            Scrubber(
                position: shown,
                duration: duration,
                isEnabled: nowPlaying.controls.contains(.seek),
                onDrag: { newPosition in
                    if scrubbedPosition == nil { onScrubbing(true) }
                    scrubbedPosition = newPosition
                },
                onRelease: { newPosition in
                    onSeek(newPosition)
                    scrubbedPosition = nil
                    onScrubbing(false)
                }
            )
            HStack {
                Text(PlaybackTime.text(shown, in: duration))
                Spacer()
                Text(verbatim: "-" + PlaybackTime.text(duration - shown.rounded(.down), in: duration))
            }
            .font(.system(size: 10, weight: .medium).monospacedDigit())
            .foregroundStyle(IslandPalette.secondary)
            .accessibilityHidden(true)
        }
    }
}

enum PlaybackTime {
    static func text(_ seconds: TimeInterval, in duration: TimeInterval) -> String {
        let whole = Duration.seconds(max(0, seconds).rounded(.down))
        return whole.formatted(.time(pattern: duration >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }
}
