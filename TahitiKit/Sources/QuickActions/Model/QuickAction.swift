import Foundation
import TahitiUI

struct ShellCommand: Codable, Equatable, Sendable {
    static let timeoutOptions: [TimeInterval] = [10, 30, 60, 300, 1800]

    var script: String
    var timeout: TimeInterval = 30
}

enum ActionTarget: Codable, Equatable, Sendable {
    case application(FileReference)
    case file(FileReference)
    case website(URL)
    case shortcut(name: String)
    case command(ShellCommand)
    case system(SystemAction)

    init(url: URL) {
        guard url.isFileURL else {
            self = .website(url)
            return
        }
        let reference = FileReference(url: url)
        self = url.pathExtension.lowercased() == "app" ? .application(reference) : .file(reference)
    }

    var file: FileReference? {
        switch self {
        case let .application(reference), let .file(reference): reference
        default: nil
        }
    }

    var kind: ActionKind {
        switch self {
        case .application: .application
        case .file: .file
        case .website: .website
        case .shortcut: .shortcut
        case .command: .command
        case .system: .system
        }
    }

    var defaultTitle: String {
        switch self {
        case let .application(reference), let .file(reference): reference.displayName
        case let .website(url): url.host()?.replacing(/^www\./, with: "") ?? url.absoluteString
        case let .shortcut(name): name
        case .command: String(localized: "Command")
        case let .system(action): action.title
        }
    }

    var defaultSymbolName: String {
        if case let .system(action) = self { return action.symbolName }
        return kind.symbolName
    }

    func replacingFile(with reference: FileReference) -> Self {
        switch self {
        case .application: .application(reference)
        case .file: .file(reference)
        default: self
        }
    }
}

enum ActionKind: CaseIterable, Identifiable {
    case application, file, website, shortcut, command, system

    var id: Self { self }

    var symbolName: String {
        switch self {
        case .application: "app.fill"
        case .file: "folder.fill"
        case .website: "globe"
        case .shortcut: "square.2.layers.3d.fill"
        case .command: "terminal.fill"
        case .system: "gearshape.fill"
        }
    }
}

enum ActionTint: String, Codable, CaseIterable, Identifiable, Sendable {
    case teal, blue, indigo, purple, pink, red, orange, yellow, green, gray

    var id: Self { self }
}

struct QuickAction: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var target: ActionTarget
    /// Nil follows the target, such as the app's own name.
    var customName: String?
    /// Nil shows the real icon of apps and files, or the default symbol.
    var customSymbolName: String?
    var tint = ActionTint.teal
    var shortcut: KeyCombo?

    var title: String { customName ?? target.defaultTitle }

    var needsConfirmation: Bool {
        if case let .system(action) = target { action.needsConfirmation } else { false }
    }
}

extension QuickAction {
    /// Present on every supported Mac.
    static var defaults: [QuickAction] {
        let apps = ["Notes", "Calculator", "System Settings", "Utilities/Activity Monitor"]
        return [
            QuickAction(target: .system(.takeScreenshot), tint: .teal),
            QuickAction(target: .system(.openDownloads), tint: .blue),
            QuickAction(target: .system(.toggleDarkMode), tint: .indigo),
            QuickAction(target: .system(.lockScreen), tint: .orange),
        ] + apps.map {
            QuickAction(target: ActionTarget(url: URL(filePath: "/System/Applications/\($0).app")))
        }
    }
}

/// Skips entries that can't be read instead of losing the whole list.
struct StoredActions: Codable {
    private struct Entry: Codable {
        let action: QuickAction?

        init(action: QuickAction) {
            self.action = action
        }

        init(from decoder: any Decoder) {
            action = try? QuickAction(from: decoder)
        }

        func encode(to encoder: any Encoder) throws {
            try action?.encode(to: encoder)
        }
    }

    let actions: [QuickAction]

    init(actions: [QuickAction]) {
        self.actions = actions
    }

    init(from decoder: any Decoder) throws {
        actions = try [Entry](from: decoder).compactMap(\.action)
    }

    func encode(to encoder: any Encoder) throws {
        try actions.map(Entry.init).encode(to: encoder)
    }
}
