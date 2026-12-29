import SwiftUI

struct AgendaSettingsView: View {
    @Bindable var controller: AgendaController

    var body: some View {
        Form {
            if controller.eventAccess == .authorized {
                upcomingSection
                Section("Calendars") { calendarToggles(source: .events) }
                remindersSection
            } else {
                Section {
                    accessRow("Tahiti needs access to show your calendars.", source: .events)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var upcomingSection: some View {
        Section("Upcoming events") {
            Picker("Alert me", selection: $controller.settings.leadMinutes) {
                ForEach(AgendaSettings.leadOptions, id: \.self) { Text("\($0) min before").tag($0) }
            }
            Toggle("Show a notice in the island", isOn: $controller.settings.postsNotices)
            Toggle("Show a countdown in the closed island", isOn: $controller.settings.showsCountdown)
        }
    }

    private var remindersSection: some View {
        Section("Reminders") {
            if controller.reminderAccess == .authorized {
                Toggle("Show reminders with a due date", isOn: $controller.settings.showsReminders)
                if controller.settings.showsReminders { calendarToggles(source: .reminders) }
            } else {
                accessRow("Show reminders next to your events.", source: .reminders)
            }
        }
    }

    private func accessRow(_ message: LocalizedStringKey, source: AgendaSource) -> some View {
        let access = source == .events ? controller.eventAccess : controller.reminderAccess
        let canAsk = access == .notDetermined || access == .writeOnly
        return LabeledContent {
            Button(canAsk ? "Allow Access" : "Open System Settings") {
                Task { await controller.requestAccess(to: source) }
            }
        } label: {
            Text(message)
        }
    }

    private func calendarToggles(source: AgendaSource) -> some View {
        ForEach(controller.calendars.filter { $0.source == source }) { calendar in
            Toggle(isOn: isShown(calendar)) {
                HStack(spacing: 8) {
                    Circle().fill(calendar.color).frame(width: 9, height: 9)
                    Text(verbatim: calendar.title)
                    Text(verbatim: calendar.account).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func isShown(_ calendar: AgendaCalendar) -> Binding<Bool> {
        Binding {
            !controller.settings.hiddenCalendarIDs.contains(calendar.id)
        } set: { isShown in
            if isShown {
                controller.settings.hiddenCalendarIDs.remove(calendar.id)
            } else {
                controller.settings.hiddenCalendarIDs.insert(calendar.id)
            }
        }
    }
}
