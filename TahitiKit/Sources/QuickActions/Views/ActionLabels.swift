import SwiftUI

extension ActionTint {
    var color: Color {
        switch self {
        case .teal: .teal
        case .blue: .blue
        case .indigo: .indigo
        case .purple: .purple
        case .pink: .pink
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .gray: .gray
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .teal: "Teal"
        case .blue: "Blue"
        case .indigo: "Indigo"
        case .purple: "Purple"
        case .pink: "Pink"
        case .red: "Red"
        case .orange: "Orange"
        case .yellow: "Yellow"
        case .green: "Green"
        case .gray: "Gray"
        }
    }
}

extension ActionKind {
    var title: LocalizedStringKey {
        switch self {
        case .application: "App"
        case .file: "File or Folder"
        case .website: "Website"
        case .shortcut: "Shortcut"
        case .command: "Shell Command"
        case .system: "System Action"
        }
    }
}

extension ActionDraft.Problem {
    var message: String {
        switch self {
        case .missingFile: String(localized: "Choose what to open.")
        case .invalidAddress: String(localized: "Enter a valid address, such as example.com.")
        case .missingShortcut: String(localized: "Choose a shortcut.")
        case .missingScript: String(localized: "Enter a command.")
        case .unknownSymbol: String(localized: "There is no SF Symbol with that name.")
        case let .shortcutUsed(name): String(localized: "This keyboard shortcut is already used by \(name).")
        case .shortcutUnavailable:
            String(
                localized: "This keyboard shortcut is used by another app or part of Tahiti. Record a different one."
            )
        }
    }
}
