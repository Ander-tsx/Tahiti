import SwiftUI

struct HomeSettingsView: View {
    @Bindable var home: HomeModule

    var body: some View {
        Form {
            Section {
                Toggle("Always open the island on Home", isOn: $home.opensFirst)
            } footer: {
                Text("When off, the island opens on the last tab you used.")
                    .foregroundStyle(.secondary)
            }
            Section {
                LabeledContent("Widgets") {
                    Button("Edit Widgets", action: home.startEditing)
                    Button("Restore Defaults", action: home.restoreSuggested)
                }
            } footer: {
                Text("You can also right-click any widget to change its size or remove it.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
