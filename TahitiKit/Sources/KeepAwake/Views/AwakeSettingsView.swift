import SwiftUI
import TahitiUI

struct AwakeSettingsView: View {
    @Bindable var module: KeepAwakeModule

    private var hasBattery: Bool { module.controller.power.level != nil }

    var body: some View {
        Form {
            sessions
            automation
            if hasBattery { battery }
            if hasBattery || module.controller.closedLid.isSleepDisabled {
                ClosedLidSection(
                    isAllowed: $module.settings.allowsClosedLid, controller: module.controller.closedLid
                )
            }
        }
        .formStyle(.grouped)
        .onAppear { module.controller.closedLid.refresh() }
    }

    private var sessions: some View {
        Section("Sessions") {
            Picker("Default length", selection: $module.settings.defaultDuration) {
                Text("Until turned off").tag(TimeInterval?.none)
                ForEach(PlanStep.presets, id: \.self) { duration in
                    Text(AwakeFormat.duration(duration)).tag(TimeInterval?.some(duration))
                }
            }
            LabeledContent("Turn on or off") {
                HotKeyRecorder(combo: $module.settings.shortcut)
            }
            if module.isShortcutUnavailable {
                Label(
                    "This shortcut is already in use. Record a different one.",
                    systemImage: "exclamationmark.triangle"
                )
                .foregroundStyle(.orange)
            }
            Toggle(isOn: $module.settings.keepsDisplayOn) {
                Text("Keep the display on")
                Text("When off, the display can sleep while your Mac keeps working.")
            }
            Toggle("Show a notice when a session starts or ends", isOn: $module.settings.showsNotices)
        }
    }

    private var automation: some View {
        Section("Start automatically") {
            Toggle("When Tahiti opens", isOn: $module.settings.startsAtLaunch)
            if hasBattery {
                Toggle(isOn: $module.settings.startsOnPowerAdapter) {
                    Text("When connected to a power adapter")
                    Text("The session ends when you disconnect it.")
                }
            }
        }
    }

    private var battery: some View {
        Section("Battery") {
            Toggle("End when the battery is low", isOn: $module.settings.endsOnLowBattery)
            if module.settings.endsOnLowBattery {
                Stepper(value: $module.settings.batteryThreshold, in: 5 ... 80, step: 5) {
                    LabeledContent("End below") {
                        Text(module.settings.batteryThreshold, format: .percent).monospacedDigit()
                    }
                }
            }
        }
    }
}

private struct ClosedLidSection: View {
    @Binding var isAllowed: Bool
    let controller: ClosedLidController

    var body: some View {
        Section {
            Toggle(isOn: $isAllowed) {
                Text("Offer to keep awake with the lid closed")
                Text("Adds a switch to Keep Awake. macOS asks for an administrator password each time it changes.")
            }
            if controller.isSleepDisabled {
                LabeledContent {
                    Button(controller.isPending ? "Waiting…" : "Allow Sleep…") { controller.allowSleep() }
                        .disabled(controller.isPending)
                } label: {
                    Label("Sleep is disabled on this Mac", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    if !controller.isOwned { Text("Another app or a Terminal command turned this on.") }
                }
            }
        } header: {
            Text("Closed lid")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("""
                This turns off sleep for the whole Mac. A closed Mac cools poorly and can get hot, so never leave \
                it running in a bag or under covers. It also keeps using the battery until it is empty.
                """)
                Text("""
                When a session ends, or the battery runs low, Tahiti asks for the password again to restore sleep. \
                Until someone approves, your Mac stays awake, even after quitting Tahiti or restarting.
                """)
            }
            .foregroundStyle(.secondary)
        }
    }
}
