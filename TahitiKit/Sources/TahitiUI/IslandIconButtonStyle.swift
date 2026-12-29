import SwiftUI

/// A symbol button whose whole frame responds to the pointer, not only the drawn symbol.
public struct IslandIconButtonStyle: ButtonStyle {
    private let size: CGSize
    private let tint: Color?
    private let background: Color

    /// Without a tint the symbol is secondary and brightens under the pointer.
    public init(size: CGSize = CGSize(width: 28, height: 28), tint: Color? = nil, background: Color = .clear) {
        self.size = size
        self.tint = tint
        self.background = background
    }

    public func makeBody(configuration: Configuration) -> some View {
        IslandIconButtonBody(configuration: configuration, size: size, tint: tint, background: background)
    }
}

private struct IslandIconButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let size: CGSize
    let tint: Color?
    let background: Color
    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .labelStyle(.iconOnly)
            .foregroundStyle(tint ?? (isHovered ? IslandPalette.primary : IslandPalette.secondary))
            .frame(width: size.width, height: size.height)
            .background(isHovered ? IslandPalette.fill : .clear, in: .capsule)
            .background(background, in: .capsule)
            .contentShape(.rect)
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .opacity(isEnabled ? 1 : 0.4)
            .animation(IslandMotion.press, value: configuration.isPressed)
            .animation(IslandMotion.press, value: isHovered)
            .onHover { isHovered = $0 }
    }
}
