import SwiftUI
import TahitiUI

struct AgendaActivityCountdown: View {
    let event: AgendaItem
    let locale: Locale

    var body: some View {
        TimelineView(.periodic(from: event.start.addingTimeInterval(-86400), by: 60)) { timeline in
            Text(
                AgendaFormat
                    .countdown(to: event.start, from: timeline.date, locale: locale) ?? String(localized: "Now")
            )
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(IslandPalette.primary)
            .lineLimit(1)
        }
    }
}

struct AgendaActivityIcon: View {
    let event: AgendaItem

    var body: some View {
        Image(systemName: event.callURL == nil ? "calendar" : "video.fill")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(event.color)
            .accessibilityLabel(Text(verbatim: event.displayTitle))
    }
}
