import SwiftUI
import TahitiUI

struct DayAgendaView: View {
    let controller: AgendaController

    var body: some View {
        let items = controller.selectedItems
        VStack(alignment: .leading, spacing: 5) {
            Text(verbatim: title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(IslandPalette.primary)
                .frame(height: 22)
            if items.isEmpty {
                IslandEmptyState(symbolName: "calendar", title: "No events", message: "Nothing planned for this day.")
            } else {
                TimelineView(.everyMinute) { timeline in
                    list(items, now: timeline.date)
                }
            }
        }
    }

    private var title: String {
        let day = AgendaFormat.day(controller.selectedDay, calendar: controller.calendar, locale: controller.locale)
        return controller.selectedDay == controller.today ? String(localized: "Today, \(day)") : day
    }

    private func list(_ items: [AgendaItem], now: Date) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(items) { AgendaRow(controller: controller, item: $0, now: now) }
                }
            }
            .scrollIndicators(.never)
            .clipShape(.rect(cornerRadius: IslandMetrics.controlRadius, style: .continuous))
            .onAppear { scroll(to: items, now: now, proxy: proxy) }
            .onChange(of: controller.selectedDay) { scroll(to: items, now: now, proxy: proxy) }
        }
    }

    /// Reveals the current or next event, with past ones above it.
    private func scroll(to items: [AgendaItem], now: Date, proxy: ScrollViewProxy) {
        guard controller.selectedDay == controller.today,
              items.contains(where: { $0.isPast(at: now) }),
              let target = items.first(where: { !$0.isAllDay && !$0.isPast(at: now) })
        else { return }
        proxy.scrollTo(target.id, anchor: .top)
    }
}

private struct AgendaRow: View {
    let controller: AgendaController
    let item: AgendaItem
    let now: Date
    @State private var isHovered = false

    private var isCurrent: Bool { item.isCurrent(at: now) }

    var body: some View {
        HStack(spacing: 8) {
            Button { controller.show(item) } label: { details }
                .buttonStyle(.plain)
                .help(item.source == .events ? "Show in Calendar" : "Show in Reminders")
            if item.callURL != nil, !item.isPast(at: now) {
                Button("Join", systemImage: "video.fill") { controller.joinCall(of: item) }
                    .buttonStyle(IslandButtonStyle(isProminent: isCurrent || controller.highlighted == item))
                    .help("Join the video call")
            }
        }
        .padding(.horizontal, 8)
        .frame(height: item.isAllDay ? 26 : 38)
        .background(background, in: .rect(cornerRadius: IslandMetrics.controlRadius, style: .continuous))
        .opacity(item.isPast(at: now) ? 0.5 : 1)
        .onHover { isHovered = $0 }
    }

    private var details: some View {
        HStack(spacing: 8) {
            marker
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: item.displayTitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(IslandPalette.primary)
                if !item.isAllDay {
                    Text(verbatim: subtitle)
                        .font(.system(size: 10.5))
                        .monospacedDigit()
                        .foregroundStyle(IslandPalette.secondary)
                }
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if item.isAllDay, item.source == .events {
                Text("All day")
                    .font(.system(size: 10.5))
                    .foregroundStyle(IslandPalette.secondary)
            }
        }
        .contentShape(.rect)
    }

    @ViewBuilder
    private var marker: some View {
        if item.source == .reminders {
            Image(systemName: "circle")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(item.color)
        } else {
            Capsule().fill(item.color).frame(width: 3, height: item.isAllDay ? 14 : 26)
        }
    }

    private var subtitle: String {
        let time = AgendaFormat.timeRange(of: item, calendar: controller.calendar, locale: controller.locale)
        guard let location = item.location, !location.isEmpty, URL(string: location)?.scheme == nil else { return time }
        return "\(time) · \(location.replacing("\n", with: ", "))"
    }

    private var background: Color {
        if isCurrent { return item.color.opacity(isHovered ? 0.36 : 0.28) }
        return isHovered ? IslandPalette.fillHover : IslandPalette.fill
    }
}
