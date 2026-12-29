import SwiftUI
import TahitiUI

/// A Control Center style bar that responds to dragging anywhere on it, scrolling and assistive adjustments.
struct IslandSlider: View {
    let label: LocalizedStringKey
    let symbolName: String
    let value: Double
    var isDimmed = false
    let onChange: (Double) -> Void

    @State private var dragValue: Double?
    @State private var isHovered = false
    private static let height: CGFloat = 34

    private var shown: Double { dragValue ?? value }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(isHovered ? IslandPalette.fillHover : IslandPalette.fill)
                Rectangle()
                    .fill(.white.opacity(isDimmed ? 0.35 : 0.95))
                    .frame(width: proxy.size.width * shown)
                icon(.white.opacity(0.8))
                icon(.black.opacity(0.7))
                    .mask(alignment: .leading) {
                        Rectangle().frame(width: proxy.size.width * shown)
                    }
            }
            .clipShape(.rect(cornerRadius: 12, style: .continuous))
            .contentShape(.rect)
            .gesture(drag(width: proxy.size.width))
            .overlay { ScrollReader { onChange((value + $0).clampedToUnit) } }
        }
        .frame(height: Self.height)
        .onHover { isHovered = $0 }
        .animation(IslandMotion.press, value: isHovered)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(Text(shown, format: .percent.precision(.fractionLength(0))))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onChange((value + 0.0625).clampedToUnit)
            case .decrement: onChange((value - 0.0625).clampedToUnit)
            @unknown default: break
            }
        }
    }

    private func icon(_ color: Color) -> some View {
        Image(systemName: symbolName)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 24, height: Self.height, alignment: .leading)
            .padding(.leading, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func drag(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { gesture in
                guard width > 0 else { return }
                let new = (gesture.location.x / width).clampedToUnit
                guard new != dragValue else { return }
                dragValue = new
                onChange(new)
            }
            .onEnded { _ in dragValue = nil }
    }
}
