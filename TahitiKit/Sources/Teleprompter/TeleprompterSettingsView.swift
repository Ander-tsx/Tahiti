import SwiftUI
import TahitiUI

struct TeleprompterSettingsView: View {
    @Bindable var controller: TeleprompterController

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    Slider(value: speed, in: speedRange, step: Double(TeleprompterSettings.speedStep)) {
                        EmptyView()
                    }
                    Text("\(controller.settings.speed) words per minute")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 150, alignment: .trailing)
                } label: {
                    Text("Speed").fixedSize()
                }
                LabeledContent {
                    Slider(
                        value: $controller.settings.fontSize, in: TeleprompterSettings.fontSizes,
                        step: TeleprompterSettings.fontStep
                    ) { EmptyView() }
                    Text(verbatim: "\(Int(controller.settings.fontSize)) pt")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 150, alignment: .trailing)
                } label: {
                    Text("Text size").fixedSize()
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

    private var speedRange: ClosedRange<Double> {
        Double(TeleprompterSettings.speeds.lowerBound) ... Double(TeleprompterSettings.speeds.upperBound)
    }

    private var speed: Binding<Double> {
        Binding(get: { Double(controller.settings.speed) }, set: { controller.settings.speed = Int($0) })
    }
}
