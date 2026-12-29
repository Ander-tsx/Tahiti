import SwiftUI

/// Shape of a widget in the four columns of Home.
public enum WidgetSize: String, Codable, CaseIterable, Sendable {
    case small, medium, tall, large

    /// Two rows are as high as an ordinary module.
    public static let cell = CGSize(width: 131, height: 86)

    public var columns: Int { self == .small || self == .tall ? 1 : 2 }
    public var rows: Int { self == .small || self == .medium ? 1 : 2 }

    public var size: CGSize {
        CGSize(
            width: CGFloat(columns) * (Self.cell.width + IslandMetrics.spacing) - IslandMetrics.spacing,
            height: CGFloat(rows) * (Self.cell.height + IslandMetrics.spacing) - IslandMetrics.spacing
        )
    }
}

/// A symbol and a few words, for widgets with nothing else to show.
public struct WidgetMessage: View {
    private let symbolName: String
    private let title: LocalizedStringKey

    public init(symbolName: String, title: LocalizedStringKey) {
        self.symbolName = symbolName
        self.title = title
    }

    public var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbolName)
                .font(.system(size: 20, weight: .light))
                .foregroundStyle(IslandPalette.tertiary)
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(IslandPalette.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .widgetPadding(alignment: .center)
        .contentShape(.rect)
    }
}

public extension View {
    func widgetPadding(alignment: Alignment = .topLeading) -> some View {
        padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }

    /// Tells one appearance of a view from the next, which may begin before the previous one ends.
    func onVisibilityChange(_ change: @escaping (UUID, Bool) -> Void) -> some View {
        modifier(VisibilityReporter(change: change))
    }
}

private struct VisibilityReporter: ViewModifier {
    let change: (UUID, Bool) -> Void
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { change(id, true) }
            .onDisappear { change(id, false) }
    }
}
