import Foundation

enum SystemAction: String, Codable, CaseIterable, Identifiable, Sendable {
    case takeScreenshot, openDownloads, toggleDarkMode, lockScreen, sleepDisplay, startScreenSaver, missionControl
    case emptyTrash

    var id: Self { self }

    var title: String {
        switch self {
        case .takeScreenshot: String(localized: "Screenshot")
        case .openDownloads: String(localized: "Downloads")
        case .toggleDarkMode: String(localized: "Dark Mode")
        case .lockScreen: String(localized: "Lock Screen")
        case .sleepDisplay: String(localized: "Sleep Display")
        case .startScreenSaver: String(localized: "Screen Saver")
        case .missionControl: String(localized: "Mission Control")
        case .emptyTrash: String(localized: "Empty Trash")
        }
    }

    var symbolName: String {
        switch self {
        case .takeScreenshot: "camera.viewfinder"
        case .openDownloads: "arrow.down.circle.fill"
        case .toggleDarkMode: "circle.lefthalf.filled"
        case .lockScreen: "lock.fill"
        case .sleepDisplay: "moon.zzz.fill"
        case .startScreenSaver: "sparkles.tv.fill"
        case .missionControl: "rectangle.3.group.fill"
        case .emptyTrash: "trash.fill"
        }
    }

    var needsConfirmation: Bool { self == .emptyTrash }

    /// The app macOS asks permission to control, if any.
    var controlledApp: String? {
        switch self {
        case .toggleDarkMode: "System Events"
        case .emptyTrash: "Finder"
        default: nil
        }
    }

    var step: ActionStep {
        switch self {
        case .takeScreenshot:
            // The screenshot toolbar needs no Screen Recording permission, unlike running screencapture.
            .openApplication(URL(filePath: "/System/Applications/Utilities/Screenshot.app"))
        case .openDownloads:
            .open(.downloadsDirectory)
        case .toggleDarkMode:
            .run(.appleScript(
                "tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode"
            ))
        case .lockScreen:
            .lockScreen
        case .sleepDisplay:
            .run(Command(executable: "/usr/bin/pmset", arguments: ["displaysleepnow"], timeout: 10))
        case .startScreenSaver:
            .openApplication(URL(filePath: "/System/Library/CoreServices/ScreenSaverEngine.app"))
        case .missionControl:
            .openApplication(URL(filePath: "/System/Applications/Mission Control.app"))
        case .emptyTrash:
            .run(.appleScript("tell application \"Finder\" to empty trash"))
        }
    }
}
