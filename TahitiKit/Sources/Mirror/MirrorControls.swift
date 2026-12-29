import SwiftUI
import TahitiUI

struct MirrorControls: View {
    @Bindable var controller: MirrorController

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                ForEach(MirrorShape.allCases, id: \.self, content: shapeButton)
            }
            HStack(spacing: 8) {
                Image(systemName: "minus.magnifyingglass").accessibilityHidden(true)
                Slider(
                    value: $controller.settings.zoom,
                    in: MirrorSettings.zoomRange,
                    onEditingChanged: controller.setPinned
                )
                .controlSize(.small)
                .tint(IslandPalette.accentTint)
                .accessibilityLabel("Zoom")
                Image(systemName: "plus.magnifyingglass").accessibilityHidden(true)
            }
            .font(.system(size: 11))
            .foregroundStyle(IslandPalette.secondary)
            .padding(.horizontal, 6)
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(controller.devices) { CameraRow(controller: controller, device: $0) }
                }
            }
            .scrollIndicators(.never)
            Label("Live only, never recorded", systemImage: "lock.fill")
                .font(.system(size: 10))
                .foregroundStyle(IslandPalette.tertiary)
        }
        .padding(.vertical, 4)
    }

    private func shapeButton(_ shape: MirrorShape) -> some View {
        let isSelected = controller.settings.shape == shape
        return Button { controller.settings.shape = shape } label: {
            Label(shape.title, systemImage: shape.symbolName)
                .labelStyle(.iconOnly)
                .foregroundStyle(isSelected ? IslandPalette.accentTint : IslandPalette.secondary)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(IslandButtonStyle())
        .help(shape.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct CameraRow: View {
    let controller: MirrorController
    let device: CameraDevice
    @State private var isHovered = false

    private var isActive: Bool { controller.activeDeviceID == device.id }

    var body: some View {
        Button { controller.settings.cameraID = device.id } label: {
            HStack(spacing: 7) {
                Image(systemName: device.kind.symbolName)
                    .foregroundStyle(isActive ? IslandPalette.accentTint : IslandPalette.secondary)
                    .frame(width: 16)
                Text(verbatim: device.name)
                    .foregroundStyle(isActive ? IslandPalette.primary : IslandPalette.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if isActive {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(IslandPalette.accentTint)
                }
            }
            .font(.system(size: 11.5, weight: .medium))
            .padding(.horizontal, 8)
            .frame(height: 26)
            .background(
                isActive || isHovered ? IslandPalette.fill : .clear,
                in: .rect(cornerRadius: IslandMetrics.controlRadius, style: .continuous)
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}

private extension MirrorShape {
    var title: LocalizedStringKey {
        switch self {
        case .wide: "Wide"
        case .square: "Square"
        case .circle: "Circle"
        }
    }

    var symbolName: String {
        switch self {
        case .wide: "rectangle"
        case .square: "square"
        case .circle: "circle"
        }
    }
}

private extension CameraDevice.Kind {
    var symbolName: String {
        switch self {
        case .builtIn: "laptopcomputer"
        case .continuity: "iphone"
        case .external: "web.camera"
        }
    }
}
