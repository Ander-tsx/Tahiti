import Foundation

/// Decides which event deserves attention now and when that answer next changes.
struct UpcomingSchedule {
    /// How long an event stays in the closed island after it begins, so there is time to join.
    static let lingering: TimeInterval = 300
    private static let noticeGrace: TimeInterval = 60

    let events: [AgendaItem]
    let lead: TimeInterval

    init(items: [AgendaItem], leadMinutes: Int) {
        events = items.filter { $0.source == .events && !$0.isAllDay }.sorted { $0.start < $1.start }
        lead = TimeInterval(leadMinutes * 60)
    }

    /// An upcoming event wins over one that has already begun.
    func highlighted(at date: Date) -> AgendaItem? {
        let visible = events.filter { $0.start - lead <= date && date < hideDate(of: $0) }
        return visible.first { $0.start > date } ?? visible.last
    }

    func needingNotice(at date: Date) -> [AgendaItem] {
        events.filter { $0.start - lead <= date && date < $0.start + Self.noticeGrace }
    }

    func nextChange(after date: Date) -> Date? {
        events.flatMap { [$0.start - lead, $0.start, hideDate(of: $0)] }.filter { $0 > date }.min()
    }

    private func hideDate(of event: AgendaItem) -> Date {
        max(event.start, min(event.end, event.start + Self.lingering))
    }
}
