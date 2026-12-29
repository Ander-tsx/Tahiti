import SwiftUI

struct ControlsSettingsView: View {
    @Bindable var module: ControlsModule

    var body: some View {
        Form {
            Section {
                Toggle("Volume", isOn: $module.settings.showsVolumeNotices)
                if module.model.brightness != nil {
                    Toggle("Brightness", isOn: $module.settings.showsBrightnessNotices)
                }
            } header: {
                Text("Show changes in the island")
            } footer: {
                Text(
                    "Appears when you use the keyboard, Control Center or another app. macOS still shows its own level."
                )
                .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
