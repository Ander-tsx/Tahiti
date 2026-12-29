import Foundation

/// What the system is asked to do for an action.
enum ActionStep: Equatable {
    case openApplication(URL)
    case open(URL)
    case run(Command)
    case lockScreen
}

struct Command: Equatable, Sendable {
    let executable: String
    let arguments: [String]
    /// Nil waits for as long as it takes, for example while a shortcut asks for input.
    let timeout: TimeInterval?

    static func appleScript(_ source: String) -> Self {
        Self(executable: "/usr/bin/osascript", arguments: ["-e", source], timeout: 120)
    }
}

extension ActionTarget {
    var step: ActionStep {
        switch self {
        case let .application(reference): .openApplication(reference.url)
        case let .file(reference): .open(reference.url)
        case let .website(url): .open(url)
        case let .shortcut(name):
            // "--" keeps a name that starts with a dash from being read as an option.
            .run(Command(executable: "/usr/bin/shortcuts", arguments: ["run", "--", name], timeout: nil))
        case let .command(command):
            .run(Command(executable: "/bin/zsh", arguments: ["-lc", command.script], timeout: command.timeout))
        case let .system(action): action.step
        }
    }
}
