import SwiftUI
import TahitiUI

struct LyricsView: View {
    let model: LyricsModel
    /// Nil when the player cannot jump to a position.
    let onSeek: ((TimeInterval) -> Void)?

    var body: some View {
        Group {
            switch model.state {
            case .off: Color.clear
            case .searching:
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Looking for lyrics")
            case .missing: message("quote.bubble", "No lyrics for this one")
            case .failed:
                VStack(spacing: 10) {
                    message("wifi.exclamationmark", "The lyrics could not be loaded")
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Try Again", action: model.retry)
                        .buttonStyle(IslandButtonStyle())
                }
            case .found(.instrumental): message("pianokeys", "This one is instrumental")
            case let .found(.plain(text)): PlainLyrics(text: text)
            case let .found(.synced(lines)):
                SyncedLyrics(lines: lines, currentIndex: model.currentIndex, onSeek: onSeek)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func message(_ symbolName: String, _ text: LocalizedStringKey) -> some View {
        VStack(spacing: 8) {
            Image(systemName: symbolName)
                .font(.system(size: 20, weight: .light))
                .foregroundStyle(IslandPalette.tertiary)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(IslandPalette.secondary)
                .multilineTextAlignment(.center)
        }
    }
}

private struct SyncedLyrics: View {
    let lines: [Lyrics.Line]
    let currentIndex: Int?
    let onSeek: ((TimeInterval) -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(lines.indices, id: \.self) { index in
                        line(index).id(index)
                    }
                }
                .padding(.vertical, 62)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .mask(LyricsFade())
            .onAppear { proxy.scrollTo(currentIndex ?? 0, anchor: .center) }
            .onChange(of: currentIndex) { _, index in
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.45)) {
                    proxy.scrollTo(index ?? 0, anchor: .center)
                }
            }
        }
    }

    private func line(_ index: Int) -> some View {
        let line = lines[index]
        let isCurrent = index == currentIndex
        return Button {
            onSeek?(line.start)
        } label: {
            Text(verbatim: line.text.isEmpty ? "♪" : line.text)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(isCurrent ? IslandPalette.primary : IslandPalette.tertiary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(onSeek != nil)
        .animation(IslandMotion.content, value: isCurrent)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

private struct PlainLyrics: View {
    let text: String

    var body: some View {
        ScrollView(showsIndicators: false) {
            Text(verbatim: text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(IslandPalette.secondary)
                .lineSpacing(4)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .mask(LyricsFade())
    }
}

private struct LyricsFade: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0), .init(color: .black, location: 0.2),
                .init(color: .black, location: 0.8), .init(color: .clear, location: 1),
            ],
            startPoint: .top, endPoint: .bottom
        )
    }
}
