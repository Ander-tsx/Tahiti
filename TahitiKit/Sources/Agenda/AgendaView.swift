import SwiftUI
import TahitiUI

struct AgendaView: View {
    let controller: AgendaController
    @State private var id = UUID()

    var body: some View {
        Group {
            if controller.eventAccess == .authorized {
                HStack(alignment: .top, spacing: 20) {
                    MonthView(controller: controller).frame(width: 206)
                    DayAgendaView(controller: controller)
                }
            } else {
                AgendaAccessView(controller: controller)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear { controller.viewAppeared(id) }
        .onDisappear { controller.viewDisappeared(id) }
    }
}

private struct AgendaAccessView: View {
    let controller: AgendaController

    var body: some View {
        VStack(spacing: 0) {
            switch controller.eventAccess {
            case .notDetermined:
                IslandEmptyState(
                    symbolName: "calendar.badge.plus",
                    title: "See your day at a glance",
                    message: "Tahiti reads your calendars on this Mac. Nothing leaves it."
                )
                button("Allow Access to Calendars")
            case .writeOnly:
                IslandEmptyState(
                    symbolName: "calendar.badge.exclamationmark",
                    title: "Full access needed",
                    message: "Tahiti can add events but not read them."
                )
                button("Allow Full Access")
            case .restricted:
                IslandEmptyState(
                    symbolName: "lock",
                    title: "Calendars are restricted",
                    message: "A profile or Screen Time prevents access on this Mac."
                )
                button("Open System Settings")
            case .denied, .authorized:
                IslandEmptyState(
                    symbolName: "calendar.badge.exclamationmark",
                    title: "Calendar access is off",
                    message: "Turn on Tahiti in Privacy & Security, Calendars."
                )
                button("Open System Settings")
            }
        }
        .padding(.bottom, 22)
    }

    private func button(_ title: LocalizedStringKey) -> some View {
        Button(title) {
            Task { await controller.requestAccess(to: .events) }
        }
        .buttonStyle(IslandButtonStyle(isProminent: true))
    }
}
