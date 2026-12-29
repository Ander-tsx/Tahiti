import SwiftUI
import TahitiCore
import TahitiUI
import UniformTypeIdentifiers

/// Tabs and settings. On displays with a camera housing they sit on both sides of the camera housing.
struct IslandHeader: View {
    let model: IslandModel
    @Namespace private var selection

    var body: some View {
        let descriptors = model.registry.enabled.map(\.descriptor)
        switch model.geometry.style {
        case let .housing(size):
            let split = (descriptors.count + 1) / 2
            let side = (IslandMetrics.contentSize.width - size.width) / 2 - 6
            HStack(spacing: 0) {
                tabs(Array(descriptors.prefix(split)), width: side / CGFloat(max(split, 1)), showsTitle: false)
                    .frame(width: side, alignment: .leading)
                Spacer(minLength: 0)
                HStack(spacing: 0) {
                    tabs(
                        Array(descriptors.dropFirst(split)),
                        width: (side - IslandTab.size.width) / CGFloat(max(descriptors.count - split, 1)),
                        showsTitle: false
                    )
                    Spacer(minLength: 0)
                    settingsButton
                }
                .frame(width: side)
            }
        case .pill, .notch:
            HStack(spacing: 0) {
                tabs(descriptors, width: compactWidth(count: descriptors.count), showsTitle: true)
                Spacer(minLength: IslandMetrics.spacing)
                settingsButton
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }

    /// Tabs narrow down when many features are on, leaving room for the title of the selected one.
    private func compactWidth(count: Int) -> CGFloat {
        let room = IslandMetrics.contentSize.width - IslandGeometry.headerHeight - IslandMetrics.spacing - 140
        return min(IslandTab.size.width + 2, room / CGFloat(max(count - 1, 1)))
    }

    private func tabs(_ descriptors: [ModuleDescriptor], width: CGFloat, showsTitle: Bool) -> some View {
        let selectedID = model.selectedModule?.descriptor.id
        return HStack(spacing: 2) {
            ForEach(descriptors) { descriptor in
                IslandTab(
                    descriptor: descriptor,
                    isSelected: descriptor.id == selectedID,
                    showsTitle: showsTitle,
                    width: min(width - 2, IslandTab.size.width),
                    selection: selection
                ) {
                    model.select(descriptor.id)
                }
            }
        }
        .animation(IslandMotion.press, value: selectedID)
    }

    private var settingsButton: some View {
        Button("Settings", systemImage: "gearshape.fill", action: model.openSettings)
            .labelStyle(.iconOnly)
            .buttonStyle(HeaderButtonStyle())
            .help("Settings")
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
    @State private var isDragTarget = false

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
        // Resting a dragged item on a tab opens it, so that the item can be dropped on its content.
        .onDrop(of: [.item, .data], isTargeted: $isDragTarget) { _ in false }
        .task(id: isDragTarget) {
            guard isDragTarget, await (try? Task.sleep(for: .milliseconds(350))) != nil else { return }
            action()
        }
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
    func makeBody(configuration: Configuration) -> some View {
        HeaderButtonBody(configuration: configuration)
    }
}

private struct HeaderButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @State private var isHovered = false

    var body: some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(isHovered ? IslandPalette.primary : IslandPalette.secondary)
            .frame(width: IslandGeometry.headerHeight, height: IslandGeometry.headerHeight)
            .background(isHovered ? IslandPalette.fill : .clear, in: .circle)
            .contentShape(.circle)
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(IslandMotion.press, value: isHovered)
            .onHover { isHovered = $0 }
    }
}
