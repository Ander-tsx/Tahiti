import SwiftUI
import TahitiUI

enum ActionOutcome: Equatable {
    /// Visible on its own, so it needs no notice.
    case opened
    case finished(String?)
    case failed(String?)
    case timedOut(TimeInterval)
    case automationDenied(app: String)
    case missingFile
    case cancelled

    init(_ result: CommandResult, target: ActionTarget) {
        switch result.ending {
        case let .timedOut(seconds):
            self = .timedOut(seconds)
        case .exited(0):
            if case .system = target { self = .opened } else { self = .finished(result.lastLine) }
        case let .exited(code):
            self = Self.failure(code: code, result: result, target: target)
        }
    }

    private static func failure(code: Int32, result: CommandResult, target: ActionTarget) -> Self {
        switch target {
        // -1743 is errAEEventNotPermitted.
        case let .system(action) where result.output.contains("-1743"):
            .automationDenied(app: action.controlledApp ?? "")
        case .shortcut:
            .failed(String(localized: "Check that the shortcut still exists and runs in Shortcuts."))
        default:
            .failed(result.lastLine ?? String(localized: "Exit code \(code)"))
        }
    }

    func notice(for action: QuickAction) -> Notice? {
        switch self {
        case .opened, .cancelled:
            nil
        case let .finished(detail):
            Self.notice("checkmark.circle.fill", action.title, detail, IslandPalette.accentTint, 2.5)
        case let .failed(detail):
            Self.failure(String(localized: "\(action.title) failed"), detail)
        case let .timedOut(seconds):
            Self.failure(
                String(localized: "\(action.title) was stopped"),
                String(localized: "It ran for longer than \(Self.format(seconds)).")
            )
        case let .automationDenied(app):
            Self.failure(
                String(localized: "\(action.title) needs permission"),
                String(localized: "Allow Tahiti to control \(app) in Privacy & Security › Automation.")
            )
        case .missingFile:
            Self.failure(
                String(localized: "Can’t find \(action.title)"),
                String(localized: "Choose it again in Tahiti’s settings.")
            )
        }
    }

    private static func failure(_ title: String, _ detail: String?) -> Notice {
        notice("exclamationmark.triangle.fill", title, detail, IslandPalette.warm, 5)
    }

    private static func notice(
        _ symbolName: String, _ title: String, _ detail: String?, _ tint: Color, _ duration: TimeInterval
    ) -> Notice {
        Notice(symbolName: symbolName, title: title, detail: detail, tint: tint, duration: duration)
    }

    static func format(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
    }
}
