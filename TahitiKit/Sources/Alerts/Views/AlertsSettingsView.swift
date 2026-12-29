import SwiftUI

struct AlertsSettingsView: View {
    @Bindable var module: AlertsModule

    var body: some View {
        Form {
            if module.status.power?.battery != nil { power }
            Section("Connections") {
                Toggle("Sound output changes", isOn: $module.settings.output)
                Toggle("Network lost or restored", isOn: $module.settings.network)
            }
        }
        .formStyle(.grouped)
    }

    private var power: some View {
        Section("Power") {
            Toggle("Charger connected or disconnected", isOn: $module.settings.charger)
            Toggle("Battery charged", isOn: $module.settings.charged)
            Toggle("Low battery", isOn: $module.settings.lowBattery)
            if module.settings.lowBattery {
                levelStepper("First warning", value: $module.settings.lowBatteryLevel, in: 15 ... 50)
                levelStepper("Final warning", value: $module.settings.criticalBatteryLevel, in: 5 ... 10)
            }
        }
    }

    private func levelStepper(
        _ title: LocalizedStringKey, value: Binding<Int>, in range: ClosedRange<Int>
    ) -> some View {
        Stepper(value: value, in: range, step: 5) {
            LabeledContent(title) {
                Text(verbatim: StatusFormat.percent(value.wrappedValue)).monospacedDigit()
            }
        }
    }
}
