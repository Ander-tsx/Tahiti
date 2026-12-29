import Foundation

/// What people want the island for. Each one stands for a few features.
enum Interest: String, CaseIterable, Identifiable {
    case everyday, planning, files, speed, calls, care

    /// What a new installation starts with, before any choice.
    static let suggested: Set<Interest> = [.everyday, .speed]

    var id: Self { self }

    var featureIDs: Set<String> {
        switch self {
        case .everyday: ["media", "controls", "keep-awake", "alerts"]
        case .planning: ["agenda", "focus", "notes"]
        case .files: ["clipboard", "converter"]
        case .speed: ["quick-actions", "clipboard", "notes"]
        case .calls: ["mirror", "teleprompter"]
        case .care: ["system", "keep-awake", "alerts"]
        }
    }

    var title: String {
        switch self {
        case .everyday: String(localized: "Everyday use")
        case .planning: String(localized: "Plan my day")
        case .files: String(localized: "Copy and convert")
        case .speed: String(localized: "Work faster")
        case .calls: String(localized: "Calls and videos")
        case .care: String(localized: "Look after my Mac")
        }
    }

    var symbolName: String {
        switch self {
        case .everyday: "sun.max.fill"
        case .planning: "calendar"
        case .files: "doc.on.doc.fill"
        case .speed: "bolt.fill"
        case .calls: "video.fill"
        case .care: "heart.fill"
        }
    }
}
