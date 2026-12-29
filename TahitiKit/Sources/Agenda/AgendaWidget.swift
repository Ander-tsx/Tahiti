import SwiftUI
import TahitiUI

/// Today's date and what comes next.
struct AgendaWidget: View {
    let controller: AgendaController
    let size: WidgetSize

    var body: some View {
        Group {
            if controller.eventAccess == .authorized {
                TimelineView(.everyMinute) { content(events: controller.upcoming(at: $0.date), now: $0.date) }
            } else {
                Button {
                    Task { await controller.requestAccess(to: .events) }
                } label: {
                    WidgetMessage(symbolName: "calendar.badge.plus", title: "Allow Access to Calendars")
                }
                .buttonStyle(.plain)
            }
        }
        .onVisibilityChange { id, isVisible in
            isVisible ? controller.viewAppeared(id) : controller.viewDisappeared(id)
        }
    }

    @ViewBuilder private func content(events: [AgendaItem], now: Date) -> some View {
        switch size {
        case .small:
            VStack(alignment: .leading, spacing: 0) {
                date
                Spacer(minLength: 0)
                Text(verbatim: events.first?.displayTitle ?? String(localized: "No events"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(events.isEmpty ? IslandPalette.secondary : IslandPalette.primary)
                    .lineLimit(1)
            }
            .widgetPadding()
        case .medium:
            HStack(alignment: .top, spacing: 14) {
                date
                list(events.prefix(2), now: now)
            }
            .widgetPadding()
        case .tall, .large:
            VStack(alignment: .leading, spacing: 10) {
                date
                list(events.prefix(3), now: now)
            }
            .widgetPadding()
        }
    }

    private var date: some View {
        VStack(alignment: .leading, spacing: -2) {
            Text(verbatim: weekday)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(IslandPalette.accentTint)
            Text(controller.calendar.component(.day, from: controller.today), format: .number)
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .foregroundStyle(IslandPalette.primary)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }

    private var weekday: String {
        AgendaFormat.weekday(
            controller.today, isWide: size == .large, calendar: controller.calendar, locale: controller.locale
        ).uppercased(with: controller.locale)
    }

    @ViewBuilder private func list(_ events: ArraySlice<AgendaItem>, now: Date) -> some View {
        if events.isEmpty {
            Text("No events")
                .font(.system(size: 12))
                .foregroundStyle(IslandPalette.secondary)
                .frame(maxWidth: .infinity, maxHeight: size == .medium ? .infinity : nil, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(events) { row($0, now: now) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row(_ event: AgendaItem, now: Date) -> some View {
        HStack(spacing: 7) {
            Capsule().fill(event.color).frame(width: 3, height: 26)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: event.displayTitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(IslandPalette.primary)
                Text(verbatim: time(of: event))
                    .font(.system(size: 10.5).monospacedDigit())
                    .foregroundStyle(event.isCurrent(at: now) ? event.color : IslandPalette.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if event.callURL != nil, size != .tall {
                Button("Join", systemImage: "video.fill") { controller.joinCall(of: event) }
                    .buttonStyle(IslandIconButtonStyle(
                        size: CGSize(width: 28, height: 22), tint: IslandPalette.primary,
                        background: IslandPalette.accent
                    ))
                    .font(.system(size: 10))
                    .help("Join the video call")
            }
        }
    }

    private func time(of event: AgendaItem) -> String {
        if event.isAllDay { return String(localized: "All day") }
        let time = size == .tall
            ? AgendaFormat.time(event.start, calendar: controller.calendar, locale: controller.locale)
            : AgendaFormat.timeRange(of: event, calendar: controller.calendar, locale: controller.locale)
        let isLater = controller.calendar.startOfDay(for: event.start) > controller.today
        return isLater ? String(localized: "Tomorrow, \(time)") : time
    }
}
