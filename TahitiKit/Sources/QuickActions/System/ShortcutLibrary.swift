import Foundation

/// The user's shortcuts, by name.
@MainActor
struct ShortcutLibrary {
    let system: any ActionSystem

    /// Nil when the list couldn't be read.
    func names() async -> [String]? {
        let command = Command(executable: "/usr/bin/shortcuts", arguments: ["list"], timeout: 15)
        guard let result = try? await system.run(command), result.ending == .exited(0) else { return nil }
        return result.output.split(whereSeparator: \.isNewline).map(String.init)
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
}
