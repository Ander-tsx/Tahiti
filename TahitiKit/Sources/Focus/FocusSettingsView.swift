import SwiftUI

struct FocusSettingsView: View {
    @Bindable var controller: FocusController
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section("Durations") {
                minutesStepper("Focus", value: $controller.settings.focusMinutes, range: 5 ... 120)
                minutesStepper("Short break", value: $controller.settings.shortBreakMinutes, range: 1 ... 30)
                minutesStepper("Long break", value: $controller.settings.longBreakMinutes, range: 5 ... 60)
                stepper(
                    "Sessions before a long break",
                    value: $controller.settings.sessionsBeforeLongBreak,
                    range: 2 ... 8
                ) {
                    Text($0, format: .number)
                }
            }
            Section("Flow") {
                Toggle("Start breaks automatically", isOn: $controller.settings.startsBreaksAutomatically)
                Toggle("Start focus sessions automatically", isOn: $controller.settings.startsFocusAutomatically)
            }
            Section("When a phase ends") {
                Picker("Sound", selection: soundBinding) {
                    Text("None").tag(FocusSound?.none)
                    Divider()
                    ForEach(FocusSound.allCases, id: \.self) { sound in
                        Text(verbatim: sound.rawValue).tag(FocusSound?.some(sound))
                    }
                }
                Toggle("Send a notification", isOn: notificationsBinding)
                if controller.areNotificationsDenied {
                    LabeledContent {
                        Button("Open System Settings", action: openNotificationSettings)
                    } label: {
                        Text("Notifications are turned off for Tahiti.").foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func minutesStepper(
        _ title: LocalizedStringKey, value: Binding<Int>, range: ClosedRange<Int>
    ) -> some View {
        stepper(title, value: value, range: range, step: range.lowerBound == 5 ? 5 : 1) { Text("\($0) min") }
    }

    private func stepper(
        _ title: LocalizedStringKey,
        value: Binding<Int>,
        range: ClosedRange<Int>,
        step: Int = 1,
        text: (Int) -> Text
    ) -> some View {
        LabeledContent(title) {
            HStack {
                text(value.wrappedValue).monospacedDigit()
                Stepper(title, value: value, in: range, step: step).labelsHidden()
            }
        }
    }

    private var soundBinding: Binding<FocusSound?> {
        Binding { controller.settings.sound } set: { controller.setSound($0) }
    }

    private var notificationsBinding: Binding<Bool> {
        Binding { controller.settings.sendsNotifications } set: { isOn in
            Task { await controller.setNotifications(isOn) }
        }
    }

    private func openNotificationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
        else { return }
        openURL(url)
    }
}
