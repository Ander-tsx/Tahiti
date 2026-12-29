import SwiftUI
import TahitiUI

struct MonthView: View {
    /// Six weeks under the title and the weekdays.
    static let height: CGFloat = 172

    let controller: AgendaController

    var body: some View {
        VStack(spacing: 3) {
            header
            HStack(spacing: 0) {
                ForEach(Array(MonthGrid.weekdaySymbols(calendar: controller.calendar).enumerated()), id: \.offset) {
                    Text(verbatim: $0.element)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(IslandPalette.tertiary)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            LazyVGrid(columns: Array(repeating: GridItem(spacing: 0), count: 7), spacing: 0) {
                ForEach(controller.grid.days, id: \.self) { day in
                    MonthDayCell(controller: controller, day: day)
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 2) {
            Button(action: controller.selectToday) {
                Text(verbatim: title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(IslandPalette.primary)
                    .lineLimit(1)
            }
            .buttonStyle(.plain)
            .help("Go to today")
            Spacer(minLength: 0)
            chevron("Previous month", systemImage: "chevron.left", offset: -1)
            chevron("Next month", systemImage: "chevron.right", offset: 1)
        }
        .padding(.leading, 7)
        .frame(height: 22)
    }

    private var title: String {
        let month = AgendaFormat.month(controller.grid.month, calendar: controller.calendar, locale: controller.locale)
        return month.prefix(1).uppercased(with: controller.locale) + month.dropFirst()
    }

    private func chevron(_ title: LocalizedStringKey, systemImage: String, offset: Int) -> some View {
        Button { controller.moveMonth(by: offset) } label: {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconOnly)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(IslandPalette.secondary)
                .frame(width: 22, height: 22)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(title)
    }
}

private struct MonthDayCell: View {
    let controller: AgendaController
    let day: Date
    @State private var isHovered = false

    private var isToday: Bool { day == controller.today }
    private var isSelected: Bool { day == controller.selectedDay }
    private var isInMonth: Bool {
        controller.calendar.isDate(day, equalTo: controller.grid.month, toGranularity: .month)
    }

    var body: some View {
        Button { controller.select(day) } label: {
            VStack(spacing: 1) {
                Text(controller.calendar.component(.day, from: day), format: .number)
                    .font(.system(size: 11, weight: isToday || isSelected ? .bold : .medium))
                    .monospacedDigit()
                    .foregroundStyle(foreground)
                dots
            }
            .frame(width: 24, height: 22)
            .background(background, in: .rect(cornerRadius: 7, style: .continuous))
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(
            Text(verbatim: AgendaFormat.day(day, calendar: controller.calendar, locale: controller.locale))
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var dots: some View {
        HStack(spacing: 2) {
            ForEach(Array((controller.dotColors[day] ?? []).enumerated()), id: \.offset) {
                Circle()
                    .fill(isToday && isSelected ? .white.opacity(0.8) : $0.element)
                    .frame(width: 3, height: 3)
            }
        }
        .frame(height: 3)
        .opacity(isInMonth ? 1 : 0.4)
    }

    private var foreground: Color {
        if isToday { return isSelected ? .white : IslandPalette.accentTint }
        return isInMonth ? IslandPalette.primary : IslandPalette.tertiary
    }

    private var background: Color {
        if isSelected { return isToday ? IslandPalette.accent : IslandPalette.fillHover }
        return isHovered ? IslandPalette.fill : .clear
    }
}
