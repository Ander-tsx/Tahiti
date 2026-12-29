import TahitiUI

/// Owns the island window, the settings window and the lifecycle of every module.
@MainActor
public final class ShellController {
    public let context: ModuleContext
    public let modules: [any IslandModule]

    public init(context: ModuleContext, modules: [any IslandModule]) {
        self.context = context
        self.modules = modules
    }

    public func start() {
        modules.forEach { $0.activate() }
    }

    public func stop() {
        modules.forEach { $0.deactivate() }
    }
}
