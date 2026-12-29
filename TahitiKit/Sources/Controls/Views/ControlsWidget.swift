import SwiftUI
import TahitiUI

struct ControlsWidget: View {
    let model: ControlsModel
    let size: WidgetSize

    var body: some View {
        if model.volume == nil, model.brightness == nil, model.devices.isEmpty {
            WidgetMessage(symbolName: "speaker.slash", title: "Nothing to control")
        } else if model.volume == nil, model.brightness == nil, size != .large {
            WidgetMessage(symbolName: "speaker.badge.exclamationmark", title: "Use the display’s own controls")
        } else {
            VStack(alignment: .leading, spacing: 0) {
                switch size {
                case .small, .tall:
                    level(model.volume == nil ? "Brightness" : "Volume", model.volume ?? model.brightness)
                    Spacer(minLength: 0)
                    if model.volume == nil { brightness(height: 30) } else { volume(height: 30) }
                case .medium:
                    if model.volume == nil || model.brightness == nil {
                        level(model.volume == nil ? "Brightness" : "Volume", model.volume ?? model.brightness)
                        Spacer(minLength: 0)
                    }
                    volume(height: 27)
                    if model.volume != nil { Spacer(minLength: 0) }
                    brightness(height: 27)
                case .large:
                    VStack(spacing: 8) {
                        volume(height: 32)
                        brightness(height: 32)
                    }
                    outputs.padding(.top, 8)
                }
            }
            .widgetPadding()
        }
    }

    private func level(_ title: LocalizedStringKey, _ value: Double?) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(IslandPalette.primary)
            Spacer(minLength: 0)
            if let value {
                Text(value, format: .percent.precision(.fractionLength(0)))
                    .font(.system(size: 11, weight: .medium, design: .rounded).monospacedDigit())
                    .foregroundStyle(IslandPalette.secondary)
            }
        }
        .lineLimit(1)
    }

    @ViewBuilder private func volume(height: CGFloat) -> some View {
        if let volume = model.volume {
            IslandSlider(
                label: "Volume", symbolName: LevelSymbol.volume(volume, isMuted: model.isMuted == true),
                value: volume, isDimmed: model.isMuted == true, height: height
            ) { model.setVolume($0) }
        }
    }

    @ViewBuilder private func brightness(height: CGFloat) -> some View {
        if let brightness = model.brightness {
            IslandSlider(
                label: "Brightness", symbolName: LevelSymbol.brightness(brightness), value: brightness, height: height
            ) { model.setBrightness($0) }
        }
    }

    private var outputs: some View {
        ScrollView {
            VStack(spacing: 2) {
                ForEach(model.devices) { device in
                    OutputRow(device: device, isCurrent: device.id == model.currentDeviceID) { model.select(device) }
                }
            }
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
    }
}
