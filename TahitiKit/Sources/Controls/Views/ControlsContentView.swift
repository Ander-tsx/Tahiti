import SwiftUI
import TahitiUI

struct ControlsContentView: View {
    let model: ControlsModel

    var body: some View {
        if model.devices.isEmpty, model.brightness == nil {
            IslandEmptyState(
                symbolName: "speaker.slash",
                title: "Nothing to control",
                message: "Connect speakers or headphones to adjust them here."
            )
        } else {
            HStack(spacing: IslandMetrics.spacing) {
                VStack(spacing: IslandMetrics.spacing) {
                    volumeCard
                    if let brightness = model.brightness { brightnessCard(brightness) }
                }
                if !model.devices.isEmpty {
                    OutputList(devices: model.devices, currentID: model.currentDeviceID) { model.select($0) }
                        .frame(width: 224)
                }
            }
        }
    }

    private var volumeCard: some View {
        ControlCard(title: "Volume", level: model.isMuted == true ? nil : model.volume) {
            if let isMuted = model.isMuted {
                Button(isMuted ? "Unmute" : "Mute") { model.setMuted(!isMuted) }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isMuted ? IslandPalette.warm : IslandPalette.secondary)
            }
        } control: {
            if let volume = model.volume {
                IslandSlider(
                    label: "Volume",
                    symbolName: LevelSymbol.volume(volume, isMuted: model.isMuted == true),
                    value: volume,
                    isDimmed: model.isMuted == true
                ) { model.setVolume($0) }
            } else {
                Text(volumeHint)
                    .font(.system(size: 11))
                    .foregroundStyle(IslandPalette.secondary)
                    .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
            }
        }
    }

    private var volumeHint: String {
        guard let device = model.currentDevice else { return String(localized: "No sound output") }
        return String(localized: "Use the controls on \(device.name) to change its volume.")
    }

    private func brightnessCard(_ level: Double) -> some View {
        ControlCard(title: "Brightness", level: level) {} control: {
            IslandSlider(label: "Brightness", symbolName: LevelSymbol.brightness(level), value: level) {
                model.setBrightness($0)
            }
        }
    }
}

private struct ControlCard<Accessory: View, Control: View>: View {
    let title: LocalizedStringKey
    let level: Double?
    @ViewBuilder let accessory: Accessory
    @ViewBuilder let control: Control

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(IslandPalette.primary)
                Spacer(minLength: 0)
                accessory
                if let level {
                    Text(level, format: .percent.precision(.fractionLength(0)))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(IslandPalette.secondary)
                        .frame(minWidth: 32, alignment: .trailing)
                        .accessibilityHidden(true)
                }
            }
            control
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .islandCard()
    }
}

private struct OutputList: View {
    let devices: [OutputDevice]
    let currentID: UInt32?
    let select: (OutputDevice) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Output")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(IslandPalette.primary)
                .padding(.horizontal, 8)
                .padding(.top, 4)
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(devices) { device in
                        OutputRow(device: device, isCurrent: device.id == currentID) { select(device) }
                    }
                }
            }
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(8)
        .frame(maxHeight: .infinity)
        .islandCard()
    }
}

private struct OutputRow: View {
    let device: OutputDevice
    let isCurrent: Bool
    let select: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: select) {
            HStack(spacing: 8) {
                Image(systemName: device.symbolName)
                    .font(.system(size: 12))
                    .foregroundStyle(isCurrent ? IslandPalette.accentTint : IslandPalette.secondary)
                    .frame(width: 20)
                Text(verbatim: device.name)
                    .font(.system(size: 12))
                    .foregroundStyle(IslandPalette.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
                if isCurrent {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(IslandPalette.accentTint)
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 30)
            .background(isHovered ? IslandPalette.fillHover : .clear, in: .rect(cornerRadius: 8, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(IslandMotion.press, value: isHovered)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .help(Text(verbatim: device.name))
    }
}
