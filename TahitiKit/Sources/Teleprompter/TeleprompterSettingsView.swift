import SwiftUI
import TahitiUI

struct TeleprompterSettingsView: View {
    @Bindable var controller: TeleprompterController

    var body: some View {
        Form {
            Section {
                slider("Speed", value: speed, in: speedRange, step: Double(TeleprompterSettings.speedStep)) {
                    Text("\(controller.settings.speed) words per minute")
                }
                slider(
                    "Text size", value: $controller.settings.fontSize, in: TeleprompterSettings.fontSizes,
                    step: TeleprompterSettings.fontStep
                ) {
                    Text(verbatim: "\(Int(controller.settings.fontSize)) pt")
                }
            }
            Section {
                Toggle("Count down before starting", isOn: $controller.settings.countsDown)
                Toggle(isOn: $controller.settings.isMirrored) {
                    Text("Mirror the text")
                    Text("For teleprompter glass that reflects the screen.")
                }
            }
            Section {
                LabeledContent("Start or pause") { HotKeyRecorder(combo: $controller.settings.shortcut) }
                if !controller.isShortcutAvailable {
                    Label(
                        "This shortcut is already in use. Record a different one.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(.orange)
                }
            } footer: {
                Text(
                    "While it scrolls, the island stays open even if you click in other apps. Press Escape to close it."
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
    }

    private func slider(
        _ title: LocalizedStringKey, value: Binding<Double>, in range: ClosedRange<Double>, step: Double,
        @ViewBuilder reading: () -> some View
    ) -> some View {
        HStack {
            Text(title)
            Spacer()
            Slider(value: value, in: range, step: step) { Text(title) }
                .labelsHidden()
                .frame(width: 170)
            reading()
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 150, alignment: .trailing)
        }
    }

    private var speedRange: ClosedRange<Double> {
        Double(TeleprompterSettings.speeds.lowerBound) ... Double(TeleprompterSettings.speeds.upperBound)
    }

    private var speed: Binding<Double> {
        Binding(get: { Double(controller.settings.speed) }, set: { controller.settings.speed = Int($0) })
    }
}
