import SwiftUI

struct SystemMonitorSettingsView: View {
    @Bindable var module: SystemMonitorModule

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $module.settings.showsWhenClosed) {
                    Text("Show processor and memory in the closed island")
                    Text("Anything else that is going on, such as music, takes its place.")
                }
            } footer: {
                Text(
                    "Tahiti measures only while you can see the result, so that the monitor itself uses almost nothing."
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
    }
}
