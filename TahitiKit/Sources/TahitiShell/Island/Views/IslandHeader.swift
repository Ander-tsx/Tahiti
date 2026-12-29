import SwiftUI
import TahitiCore
import TahitiUI

/// Tabs on one side, and editing, the other features and settings on the other. The camera housing, if any, sits
/// between.
struct IslandHeader: View {
    let model: IslandModel
    @Namespace private var selection

    var body: some View {
        switch model.geometry.style {
        case let .housing(size):
            let side = (IslandMetrics.contentSize.width - size.width) / 2 - 6
            HStack(spacing: 0) {
                tabs(width: side / CGFloat(max(model.tabs.count, 1)), showsTitle: false)
                    .frame(width: side, alignment: .leading)
                Spacer(minLength: 0)
                buttons
                    .frame(width: side, alignment: .trailing)
            }
        case .pill, .notch:
            HStack(spacing: 0) {
                tabs(width: IslandTab.size.width + 2, showsTitle: true)
                Spacer(minLength: IslandMetrics.spacing)
                buttons
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }

    private func tabs(width: CGFloat, showsTitle: Bool) -> some View {
        let selectedID = model.selectedModule?.descriptor.id
        return HStack(spacing: 2) {
            ForEach(model.tabs) { descriptor in
                IslandTab(
                    descriptor: descriptor,
                    isSelected: descriptor.id == selectedID,
                    showsTitle: showsTitle,
                    width: min(width - 2, IslandTab.size.width),
                    selection: selection
                ) {
                    model.select(descriptor.id)
                }
                .transition(.opacity)
            }
        }
        .animation(IslandMotion.press, value: selectedID)
    }

    private var buttons: some View {
        HStack(spacing: 2) {
            if let version = model.updater?.availableVersion {
                Button("Update to Tahiti \(version)", systemImage: "arrow.down.circle.fill", action: model.update)
                    .buttonStyle(HeaderButtonStyle(isSelected: true))
                    .help("Update to Tahiti \(version)")
            }
            if let home = model.home, model.selectedModule === home, !home.isEditing {
                Button("Edit Widgets", systemImage: "pencil", action: home.startEditing)
                    .help("Edit Widgets")
            }
            if model.hasMoreFeatures {
                Button("All Features", systemImage: "square.grid.3x3.fill", action: toggleLauncher)
                    .buttonStyle(HeaderButtonStyle(isSelected: model.showsAllFeatures))
                    .springLoaded { model.select(FeatureLauncher.id) }
                    .help("All Features")
                    .accessibilityAddTraits(model.showsAllFeatures ? .isSelected : [])
            }
            Button("Settings", systemImage: "gearshape.fill", action: model.openSettings)
                .help("Settings")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(HeaderButtonStyle())
    }

    private func toggleLauncher() {
        model.select(model.showsAllFeatures ? HomeModule.id : FeatureLauncher.id)
    }
}

private struct IslandTab: View {
    static let size = CGSize(width: 32, height: IslandGeometry.headerHeight)

    let descriptor: ModuleDescriptor
    let isSelected: Bool
    let showsTitle: Bool
    let width: CGFloat
    let selection: Namespace.ID
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: descriptor.symbolName)
                    .font(.system(size: 13, weight: .medium))
                if isSelected, showsTitle {
                    Text(verbatim: descriptor.title)
                        .font(.system(size: 12, weight: .semibold))
                        .fixedSize()
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, isSelected && showsTitle ? 11 : 0)
            .frame(minWidth: width, minHeight: Self.size.height)
            .foregroundStyle(foreground)
            .background { if isSelected { highlight } }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(IslandMotion.press, value: isHovered)
        .springLoaded(action)
        .help(Text(verbatim: descriptor.title))
        .accessibilityLabel(Text(verbatim: descriptor.title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var foreground: Color {
        if isSelected { return IslandPalette.primary }
        return isHovered ? IslandPalette.primary : IslandPalette.secondary
    }

    private var highlight: some View {
        Capsule()
            .fill(IslandPalette.fillHover)
            .matchedGeometryEffect(id: "highlight", in: selection)
    }
}

private struct HeaderButtonStyle: ButtonStyle {
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        HeaderButtonBody(configuration: configuration, isSelected: isSelected)
    }
}

private struct HeaderButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let isSelected: Bool
    @State private var isHovered = false

    var body: some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(isHovered || isSelected ? IslandPalette.primary : IslandPalette.secondary)
            .frame(width: IslandGeometry.headerHeight, height: IslandGeometry.headerHeight)
            .background(isSelected ? IslandPalette.fillHover : isHovered ? IslandPalette.fill : .clear, in: .circle)
            .contentShape(.circle)
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(IslandMotion.press, value: isHovered)
            .onHover { isHovered = $0 }
    }
}
