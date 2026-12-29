import SwiftUI
import TahitiUI

struct TransportControls: View {
    let nowPlaying: NowPlaying
    let perform: (MediaCommand) -> Void

    var body: some View {
        HStack(spacing: 18) {
            button("Previous Track", symbol: "backward.fill", size: 17, control: .previous, command: .previous)
            button(
                nowPlaying.isPlaying ? "Pause" : "Play",
                symbol: nowPlaying.isPlaying ? "pause.fill" : "play.fill",
                size: 26,
                control: .playPause,
                command: .togglePlayPause
            )
            button("Next Track", symbol: "forward.fill", size: 17, control: .next, command: .next)
        }
    }

    private func button(
        _ title: LocalizedStringKey,
        symbol: String,
        size: CGFloat,
        control: MediaControls,
        command: MediaCommand
    ) -> some View {
        Button {
            perform(command)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .medium))
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(TransportButtonStyle())
        .disabled(!nowPlaying.controls.contains(control))
        .help(title)
        .accessibilityLabel(title)
    }
}

private struct TransportButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        TransportButtonBody(configuration: configuration)
    }
}

private struct TransportButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .foregroundStyle(IslandPalette.primary)
            .frame(width: 42, height: 42)
            .background(isHovered && isEnabled ? IslandPalette.fill : .clear, in: .circle)
            .contentShape(.circle)
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .opacity(isEnabled ? 1 : 0.3)
            .animation(IslandMotion.press, value: configuration.isPressed)
            .animation(IslandMotion.press, value: isHovered)
            .onHover { isHovered = $0 }
    }
}
