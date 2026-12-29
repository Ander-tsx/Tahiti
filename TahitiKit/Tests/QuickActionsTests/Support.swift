import Foundation
@testable import QuickActions
import TahitiCore
import TahitiUI
import XCTest

@MainActor
final class FakeSystem: ActionSystem {
    var steps: [ActionStep] = []
    var result = CommandResult(ending: .exited(0), output: "")
    var error: (any Error)?
    var delay: Duration = .zero

    func openApplication(_ url: URL) async throws { try record(.openApplication(url)) }
    func open(_ url: URL) async throws { try record(.open(url)) }

    func run(_ command: Command) async throws -> CommandResult {
        try record(.run(command))
        try await Task.sleep(for: delay)
        return result
    }

    func lockScreen() -> Bool {
        steps.append(.lockScreen)
        return true
    }

    private func record(_ step: ActionStep) throws {
        steps.append(step)
        if let error { throw error }
    }
}

/// Refuses combinations that are taken, like the real center.
@MainActor
final class FakeShortcuts: ShortcutRegistering {
    var reserved: Set<KeyCombo> = []
    var registered: [String: (combo: KeyCombo, action: @MainActor () -> Void)] = [:]

    func register(_ combo: KeyCombo, id: String, action: @escaping @MainActor () -> Void) -> Bool {
        registered[id] = nil
        guard !reserved.contains(combo), !registered.values.contains(where: { $0.combo == combo }) else { return false }
        registered[id] = (combo, action)
        return true
    }

    func unregister(id: String) { registered[id] = nil }
}

@MainActor
final class Harness {
    let system = FakeSystem()
    let shortcuts = FakeShortcuts()
    let directory = FileManager.default.temporaryDirectory.appending(path: "TahitiTests-\(UUID().uuidString)")
    let context: ModuleContext
    private let suiteName = "TahitiTests.\(UUID().uuidString)"

    init() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        context = ModuleContext(
            preferences: PreferencesStore(defaults: defaults), notices: NoticeCenter(), hotKeys: HotKeyCenter(),
            island: IslandState(), storageDirectory: directory
        )
    }

    /// Starts from `actions`, or from the saved ones when nil.
    func makeStore(_ actions: [QuickAction]? = nil) -> QuickActionsStore {
        if let actions { context.preferences.save(StoredActions(actions: actions), for: "quick-actions.items") }
        let store = QuickActionsStore(
            context: context, moduleID: "quick-actions", system: system, shortcuts: shortcuts
        )
        store.activate()
        return store
    }

    func stop() {
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: directory)
    }

    func makeFile(_ name: String) throws -> URL {
        let url = directory.appending(path: name)
        try Data("x".utf8).write(to: url)
        return url
    }
}
