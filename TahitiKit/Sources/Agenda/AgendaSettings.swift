import Foundation

struct AgendaSettings: Codable, Equatable, Sendable {
    /// Stored as exclusions so calendars added later appear by default.
    var hiddenCalendarIDs: Set<String> = []
    var showsReminders = false
    var leadMinutes = 10
    var postsNotices = true
    var showsCountdown = true

    static let leadOptions = [1, 5, 10, 15, 30, 60]
}
