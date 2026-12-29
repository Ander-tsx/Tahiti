import SwiftUI

public enum IslandMetrics {
    /// Usual area of a module when the island is open. The height follows what the module asks for.
    public static let contentSize = CGSize(width: 560, height: 184)
    /// Content outside these limits is padded or scrolls.
    public static let contentHeights: ClosedRange<CGFloat> = 86 ... 324
    /// Enough for an empty state, without and with buttons.
    public static let messageHeight: CGFloat = 120
    public static let promptHeight: CGFloat = 168
    /// Maximum size of each side of a live activity.
    public static let activitySlotSize = CGSize(width: 64, height: 22)
    public static let cardRadius: CGFloat = 14
    public static let controlRadius: CGFloat = 9
    public static let spacing: CGFloat = 12
}

public enum IslandMotion {
    public static let morph = Animation.spring(response: 0.38, dampingFraction: 0.82)
    public static let content = Animation.smooth(duration: 0.22)
    public static let press = Animation.snappy(duration: 0.16)
}

/// The island surface is always black, so module content uses these instead of adaptive colors.
public enum IslandPalette {
    public static let primary = Color.white
    public static let secondary = Color.white.opacity(0.62)
    public static let tertiary = Color.white.opacity(0.38)
    public static let fill = Color.white.opacity(0.09)
    public static let fillHover = Color.white.opacity(0.16)
    public static let hairline = Color.white.opacity(0.08)
    /// Deep ocean blue for fills. Text on it is white.
    public static let accent = Color(red: 0.169, green: 0.412, blue: 0.745)
    /// Lighter accent that keeps small symbols, text and thin strokes legible on black.
    public static let accentTint = Color(red: 0.33, green: 0.58, blue: 0.93)
    public static let warm = Color(red: 1.0, green: 0.62, blue: 0.38)
}

public struct IslandButtonStyle: ButtonStyle {
    private let isProminent: Bool

    public init(isProminent: Bool = false) {
        self.isProminent = isProminent
    }

    public func makeBody(configuration: Configuration) -> some View {
        IslandButtonBody(configuration: configuration, isProminent: isProminent)
    }
}

private struct IslandButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let isProminent: Bool
    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(IslandPalette.primary)
            .padding(.horizontal, 10)
            .frame(minHeight: 26)
            .background(background, in: .rect(cornerRadius: IslandMetrics.controlRadius, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(isEnabled ? 1 : 0.4)
            .animation(IslandMotion.press, value: configuration.isPressed)
            .animation(IslandMotion.press, value: isHovered)
            .onHover { isHovered = $0 }
    }

    private var background: Color {
        if isProminent { return IslandPalette.accent.opacity(isHovered ? 1 : 0.88) }
        return isHovered ? IslandPalette.fillHover : IslandPalette.fill
    }
}

public extension View {
    func islandCard() -> some View {
        background(IslandPalette.fill, in: .rect(cornerRadius: IslandMetrics.cardRadius, style: .continuous))
    }
}

public struct IslandEmptyState: View {
    private let symbolName: String
    private let title: LocalizedStringKey
    private let message: LocalizedStringKey

    public init(symbolName: String, title: LocalizedStringKey, message: LocalizedStringKey) {
        self.symbolName = symbolName
        self.title = title
        self.message = message
    }

    public var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbolName)
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(IslandPalette.tertiary)
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(IslandPalette.primary)
            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(IslandPalette.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
