import SwiftUI
import TahitiUI

struct NotesSettingsView: View {
    @Bindable var controller: NotesController

    var body: some View {
        Form {
            Section {
                LabeledContent("New note from any app") { HotKeyRecorder(combo: $controller.shortcut) }
                if !controller.isShortcutAvailable {
                    Label(
                        "This shortcut is already in use. Record a different one.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(.orange)
                }
                Stepper(value: $controller.settings.fontSize, in: NotesSettings.fontSizes) {
                    LabeledContent("Text size") {
                        Text(verbatim: "\(Int(controller.settings.fontSize)) pt").monospacedDigit()
                    }
                }
            } footer: {
                Text("Notes are saved unencrypted in your user folder and never leave your Mac.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
    }
}
