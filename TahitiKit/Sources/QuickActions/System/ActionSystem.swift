import AppKit

@MainActor
protocol ActionSystem {
    func openApplication(_ url: URL) async throws
    func open(_ url: URL) async throws
    func run(_ command: Command) async throws -> CommandResult
    func lockScreen() -> Bool
}

struct LiveActionSystem: ActionSystem {
    func openApplication(_ url: URL) async throws {
        _ = try await NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    func open(_ url: URL) async throws {
        _ = try await NSWorkspace.shared.open(url, configuration: NSWorkspace.OpenConfiguration())
    }

    func run(_ command: Command) async throws -> CommandResult {
        try await CommandRunner.run(command)
    }

    func lockScreen() -> Bool {
        ScreenLock.lock()
    }
}
