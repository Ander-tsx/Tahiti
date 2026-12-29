import SwiftUI
import TahitiUI

struct GeneralSettingsView: View {
    let model: SettingsModel
    @Bindable private var preferences: ShellPreferences

    init(model: SettingsModel) {
        self.model = model
        preferences = model.preferences
    }

    var body: some View {
        Form {
            Section {
                LoginItemToggle(loginItem: model.loginItem)
                Toggle("Show icon in menu bar", isOn: $preferences.settings.showsMenuBarIcon)
            } footer: {
                if !preferences.settings.showsMenuBarIcon {
                    Text(
                        "To return here, use the gear in the island or open Tahiti again from the Applications folder."
                    )
                }
            }
            Section("Island") {
                Picker("Open the island", selection: $preferences.settings.openTrigger) {
                    Text("When the pointer rests on it").tag(OpenTrigger.hover)
                    Text("With a click").tag(OpenTrigger.click)
                }
                if preferences.settings.openTrigger == .hover {
                    LabeledContent("Delay before opening") {
                        Slider(value: $preferences.settings.hoverDelay, in: ShellSettings.hoverDelayRange, step: 0.05) {
                            Text("Delay before opening")
                        } minimumValueLabel: {
                            Text("None")
                        } maximumValueLabel: {
                            Text("Long")
                        }
                        .labelsHidden()
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: 260)
                    }
                }
                Toggle("Trackpad feedback when it opens", isOn: $preferences.settings.playsHaptics)
            }
            Section {
                LabeledContent("Open or close the island") {
                    HotKeyRecorder(combo: $preferences.settings.shortcut)
                }
            } header: {
                Text("Keyboard shortcut")
            } footer: {
                if !model.isShortcutAvailable {
                    Label(
                        "This shortcut is already in use. Record a different one.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(.orange)
                }
            }
            Section("Display") {
                Picker("Show the island on", selection: $preferences.settings.display) {
                    Text("The display with the menu bar").tag(DisplayPreference.menuBar)
                    Text("The built-in display").tag(DisplayPreference.builtIn)
                    Text("The display with the pointer").tag(DisplayPreference.pointer)
                }
                Toggle("Hide in full screen", isOn: $preferences.settings.hidesInFullScreen)
            }
            Section("Updates") { UpdateSettings(updater: model.updater) }
            Section {
                LabeledContent("Choose your features step by step") {
                    Button("Show Welcome Guide", action: model.showWelcome)
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct UpdateSettings: View {
    let updater: any AppUpdater

    var body: some View {
        Toggle("Check for updates automatically", isOn: Binding {
            updater.checksAutomatically
        } set: {
            updater.checksAutomatically = $0
        })
        Toggle("Install them automatically", isOn: Binding {
            updater.checksAutomatically && updater.installsAutomatically
        } set: {
            updater.installsAutomatically = $0
        })
        .disabled(!updater.checksAutomatically)
        LabeledContent {
            Button("Check Now", action: updater.check)
        } label: {
            if let version = updater.availableVersion {
                Text("Tahiti \(version) is available")
            } else {
                Text("New versions come from GitHub")
            }
        }
    }
}

struct LoginItemToggle: View {
    let loginItem: LoginItem

    var body: some View {
        Toggle("Open at login", isOn: Binding(get: { loginItem.isOn }, set: { loginItem.setOn($0) }))
        if loginItem.status == .requiresApproval {
            LabeledContent {
                Button("Open Login Items…", action: loginItem.openSystemSettings)
            } label: {
                Text("Allow Tahiti in System Settings to finish turning this on.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        if let message = loginItem.errorMessage {
            Label {
                Text(verbatim: message)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
            }
            .font(.callout)
            .foregroundStyle(.orange)
        }
    }
}
