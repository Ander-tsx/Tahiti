import Foundation
import Observation
import TahitiUI

@MainActor
protocol ShortcutRegistering {
    func register(_ combo: KeyCombo, id: String, action: @escaping @MainActor () -> Void) -> Bool
    func unregister(id: String)
}

extension HotKeyCenter: ShortcutRegistering {}

@MainActor
@Observable
final class QuickActionsStore {
    private static let actionsKey = "quick-actions.items"
    private static let confirmationPin = "quick-actions.confirmation"

    private(set) var actions: [QuickAction] = []
    private(set) var missingIDs: Set<UUID> = []
    private(set) var runningIDs: Set<UUID> = []
    private(set) var unavailableShortcutIDs: Set<UUID> = []
    /// Waiting for the user to approve something that can't be undone.
    private(set) var confirmation: QuickAction?

    @ObservationIgnored let context: ModuleContext
    @ObservationIgnored let system: any ActionSystem
    @ObservationIgnored private let moduleID: String
    @ObservationIgnored private let shortcuts: any ShortcutRegistering
    @ObservationIgnored private var tasks: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored private var isLoaded = false
    @ObservationIgnored private var isActive = false

    init(context: ModuleContext, moduleID: String, system: any ActionSystem, shortcuts: any ShortcutRegistering) {
        self.context = context
        self.moduleID = moduleID
        self.system = system
        self.shortcuts = shortcuts
    }

    func load() {
        guard !isLoaded else { return }
        isLoaded = true
        actions = context.preferences.load(StoredActions.self, for: Self.actionsKey)?.actions ?? QuickAction.defaults
    }

    func activate() {
        guard !isActive else { return }
        isActive = true
        load()
        registerShortcuts()
    }

    func deactivate() {
        guard isActive else { return }
        isActive = false
        cancelConfirmation()
        actions.forEach { shortcuts.unregister(id: shortcutID($0.id)) }
        tasks.values.forEach { $0.cancel() }
    }
}

// MARK: - Editing

extension QuickActionsStore {
    /// Adds or replaces an action. Nothing changes when the shortcut can't be used.
    func save(_ action: QuickAction) -> ActionDraft.Problem? {
        if let shortcut = action.shortcut {
            if let other = actions.first(where: { $0.id != action.id && $0.shortcut == shortcut }) {
                return .shortcutUsed(owner: other.title)
            }
            guard canRegister(shortcut) else { return .shortcutUnavailable }
        }
        if let index = actions.firstIndex(where: { $0.id == action.id }) {
            shortcuts.unregister(id: shortcutID(action.id))
            actions[index] = action
        } else {
            actions.append(action)
        }
        missingIDs.remove(action.id)
        register(action)
        persist()
        return nil
    }

    func add(_ urls: [URL]) {
        let existing = Set(actions.map(\.target.identity))
        let targets = urls.map(ActionTarget.init(url:)).filter { !existing.contains($0.identity) }
        guard !targets.isEmpty else { return }
        actions += targets.map { QuickAction(target: $0) }
        persist()
    }

    func restoreDefaults() {
        guard actions.isEmpty else { return }
        actions = QuickAction.defaults
        persist()
    }

    func delete(_ id: UUID) {
        stop(id)
        shortcuts.unregister(id: shortcutID(id))
        unavailableShortcutIDs.remove(id)
        actions.removeAll { $0.id == id }
        persist()
    }

    /// Moves an action to the position currently held by another.
    func move(_ id: UUID, to destination: UUID) {
        guard id != destination, let source = actions.firstIndex(where: { $0.id == id }),
              let target = actions.firstIndex(where: { $0.id == destination })
        else { return }
        actions.insert(actions.remove(at: source), at: target)
        persist()
    }

    func move(_ id: UUID, by offset: Int) {
        guard let index = actions.firstIndex(where: { $0.id == id }), actions.indices.contains(index + offset) else {
            return
        }
        move(id, to: actions[index + offset].id)
    }

    /// Follows files that moved and marks the ones that are gone.
    func refreshFiles() async {
        let references = actions.compactMap { action in action.target.file.map { (action.id, $0) } }
        let results = await Task.detached { references.map { ($0, $1, $1.resolved()) } }.value
        for (id, original, resolved) in results {
            apply(resolved, replacing: original, for: id)
        }
    }

    private func apply(_ resolved: FileReference?, replacing original: FileReference, for id: UUID) {
        guard let index = actions.firstIndex(where: { $0.id == id }), actions[index].target.file == original else {
            return
        }
        guard let resolved else {
            missingIDs.insert(id)
            return
        }
        missingIDs.remove(id)
        guard resolved != original else { return }
        actions[index].target = actions[index].target.replacingFile(with: resolved)
        persist()
    }

    private func persist() {
        context.preferences.save(StoredActions(actions: actions), for: Self.actionsKey)
    }
}

// MARK: - Running

extension QuickActionsStore {
    func run(_ action: QuickAction) {
        guard !runningIDs.contains(action.id) else { return }
        guard !action.needsConfirmation else {
            confirmation = action
            context.island.expand(moduleID: moduleID)
            context.island.setPinned(true, by: Self.confirmationPin)
            return
        }
        start(action)
    }

    func confirm() {
        guard let action = confirmation else { return }
        cancelConfirmation()
        start(action)
    }

    func cancelConfirmation() {
        guard confirmation != nil else { return }
        confirmation = nil
        context.island.setPinned(false, by: Self.confirmationPin)
    }

    /// A grid can leave the screen after the island has opened again with a new question, which must stay.
    func gridDisappeared() {
        let island = context.island
        if !island.isExpanded || island.selectedModuleID != moduleID { cancelConfirmation() }
    }

    /// Runs the action, after another look for its file when that was missing.
    func open(_ action: QuickAction) {
        if missingIDs.contains(action.id) {
            Task { await runIfFound(action) }
        } else {
            run(action)
        }
    }

    /// Runs an action marked as missing if its file is back, or leads to the settings where it can be chosen again.
    func runIfFound(_ action: QuickAction) async {
        await refreshFiles()
        if missingIDs.contains(action.id) { openSettings() } else { run(action) }
    }

    func openSettings() {
        context.island.openSettings(moduleID)
    }

    func stop(_ id: UUID) {
        tasks[id]?.cancel()
    }

    func waitUntilFinished(_ id: UUID) async {
        await tasks[id]?.value
    }

    private func start(_ action: QuickAction) {
        context.island.collapse()
        runningIDs.insert(action.id)
        tasks[action.id] = Task {
            let outcome = await perform(action)
            runningIDs.remove(action.id)
            tasks[action.id] = nil
            if let notice = outcome.notice(for: action) { context.notices.post(notice) }
        }
    }

    private func perform(_ action: QuickAction) async -> ActionOutcome {
        var target = action.target
        if let original = target.file {
            let resolved = await Task.detached { original.resolved() }.value
            apply(resolved, replacing: original, for: action.id)
            guard let resolved else { return .missingFile }
            target = target.replacingFile(with: resolved)
        }
        do {
            switch target.step {
            case let .openApplication(url): try await system.openApplication(url)
            case let .open(url): try await system.open(url)
            case .lockScreen: return system.lockScreen() ? .opened : .failed(nil)
            case let .run(command): return try await ActionOutcome(system.run(command), target: target)
            }
            return .opened
        } catch is CancellationError {
            return .cancelled
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}

// MARK: - Shortcuts

private extension QuickActionsStore {
    func shortcutID(_ id: UUID) -> String {
        "quick-actions.\(id.uuidString)"
    }

    func registerShortcuts() {
        for action in actions { register(action) }
    }

    func register(_ action: QuickAction) {
        unavailableShortcutIDs.remove(action.id)
        guard isActive, let shortcut = action.shortcut else { return }
        let id = action.id
        let succeeded = shortcuts.register(shortcut, id: shortcutID(id)) { [weak self] in
            guard let self, let action = actions.first(where: { $0.id == id }) else { return }
            run(action)
        }
        if !succeeded { unavailableShortcutIDs.insert(id) }
    }

    func canRegister(_ shortcut: KeyCombo) -> Bool {
        if isActive, actions.contains(where: { $0.shortcut == shortcut }) { return true }
        let probe = "quick-actions.probe"
        defer { shortcuts.unregister(id: probe) }
        return shortcuts.register(shortcut, id: probe) {}
    }
}

private extension ActionTarget {
    /// Used to avoid adding the same thing twice by dropping it again.
    var identity: String {
        switch self {
        case let .application(reference), let .file(reference): reference.path
        case let .website(url): url.absoluteString
        case let .shortcut(name): "shortcut:\(name)"
        case let .command(command): "command:\(command.script)"
        case let .system(action): "system:\(action.rawValue)"
        }
    }
}
