import SwiftUI
import TahitiCore
import TahitiUI

/// Every feature with its name, for the ones that are not in the bar.
struct FeatureLauncher: View {
    static let id = "all-features"
    private static let columnCount = 5
    private static let tileHeight: CGFloat = 66
    private static let spacing: CGFloat = 10

    let features: [ModuleDescriptor]
    let open: (String) -> Void

    static func height(count: Int) -> CGFloat {
        let rows = CGFloat((count + columnCount - 1) / columnCount)
        return rows * (tileHeight + spacing) - spacing
    }

    var body: some View {
        ScrollView {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: Self.spacing), count: Self.columnCount),
                spacing: Self.spacing
            ) {
                ForEach(features) { descriptor in
                    FeatureTile(descriptor: descriptor, height: Self.tileHeight) { open(descriptor.id) }
                }
            }
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
    }
}

private struct FeatureTile: View {
    let descriptor: ModuleDescriptor
    let height: CGFloat
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: descriptor.symbolName)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(IslandPalette.accentTint)
                    .frame(height: 22)
                Text(verbatim: descriptor.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(IslandPalette.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                isHovered ? IslandPalette.fillHover : IslandPalette.fill,
                in: .rect(cornerRadius: IslandMetrics.cardRadius, style: .continuous)
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(IslandMotion.press, value: isHovered)
        .springLoaded(action)
        .help(Text(verbatim: descriptor.summary))
    }
}
