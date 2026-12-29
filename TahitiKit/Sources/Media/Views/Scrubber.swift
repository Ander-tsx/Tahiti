import SwiftUI
import TahitiUI

struct Scrubber: View {
    private static let accessibilityStep: TimeInterval = 10

    let position: TimeInterval
    let duration: TimeInterval
    let isEnabled: Bool
    let onDrag: (TimeInterval) -> Void
    let onRelease: (TimeInterval) -> Void

    @State private var hoverX: CGFloat?
    @State private var isDragging = false

    private var isActive: Bool { isEnabled && (isDragging || hoverX != nil) }

    var body: some View {
        GeometryReader { geometry in
            track(width: geometry.size.width)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
                .gesture(drag(width: geometry.size.width), isEnabled: isEnabled)
                .onContinuousHover { phase in
                    if case let .active(location) = phase { hoverX = location.x } else { hoverX = nil }
                }
        }
        .frame(height: 16)
        .animation(IslandMotion.press, value: isActive)
        .accessibilityElement()
        .accessibilityLabel("Playback Position")
        .accessibilityValue(PlaybackTime.text(position, in: duration))
        .accessibilityAdjustableAction { direction in
            guard isEnabled else { return }
            let step = direction == .increment ? Self.accessibilityStep : -Self.accessibilityStep
            onRelease(min(duration, max(0, position + step)))
        }
    }

    private func track(width: CGFloat) -> some View {
        let height: CGFloat = isActive ? 7 : 4
        return ZStack(alignment: .leading) {
            Rectangle().fill(IslandPalette.fillHover)
            if isActive, let hoverX, !isDragging {
                Rectangle().fill(IslandPalette.fillHover).frame(width: min(width, max(0, hoverX)))
            }
            Rectangle()
                .fill(isActive ? IslandPalette.primary : Color.white.opacity(0.8))
                .frame(width: width * min(1, max(0, position / duration)))
        }
        .frame(height: height)
        .clipShape(.capsule)
        .overlay(alignment: .topLeading) {
            if isActive, let hoverX, !isDragging { preview(at: hoverX, width: width) }
        }
    }

    private func preview(at hoverX: CGFloat, width: CGFloat) -> some View {
        let labelWidth: CGFloat = 52
        return Text(PlaybackTime.text(time(at: hoverX, width: width), in: duration))
            .font(.system(size: 10, weight: .semibold).monospacedDigit())
            .foregroundStyle(IslandPalette.primary)
            .frame(width: labelWidth, height: 16)
            .offset(x: min(width - labelWidth, max(0, hoverX - labelWidth / 2)), y: -17)
            .allowsHitTesting(false)
    }

    private func drag(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                isDragging = true
                onDrag(time(at: value.location.x, width: width))
            }
            .onEnded { value in
                isDragging = false
                onRelease(time(at: value.location.x, width: width))
            }
    }

    private func time(at offset: CGFloat, width: CGFloat) -> TimeInterval {
        guard width > 0 else { return 0 }
        return duration * min(1, max(0, offset / width))
    }
}
