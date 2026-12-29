import Observation
import SwiftUI
import TahitiCore
import TahitiUI

/// Order, visibility and lifecycle of the modules.
@MainActor
@Observable
final class ModuleRegistry {
    private static let layoutKey = "shell.layout"

    private(set) var layout: ModuleLayout
    @ObservationIgnored let modules: [any IslandModule]
    @ObservationIgnored private let store: PreferencesStore
    @ObservationIgnored private var activeIDs: Set<String> = []
    @ObservationIgnored private var isRunning = false

    init(modules: [any IslandModule], store: PreferencesStore) {
        self.modules = modules
        self.store = store
        layout = store.load(for: Self.layoutKey) ?? ModuleLayout()
    }

    /// Every module except Home, which only gathers the others.
    var features: [any IslandModule] { modules.filter { $0.descriptor.id != HomeModule.id } }

    var arranged: [any IslandModule] {
        layout.arranged(modules.map(\.descriptor.id)).compactMap { module(id: $0) }
    }

    var enabled: [any IslandModule] {
        layout.enabled(modules.map(\.descriptor.id)).compactMap { module(id: $0) }
    }

    /// The module whose activity has the highest priority. The user's order breaks ties.
    var featured: (module: any IslandModule, activity: LiveActivity)? {
        var best: (module: any IslandModule, activity: LiveActivity)?
        for module in enabled {
            guard let activity = module.liveActivity else { continue }
            if let current = best, activity.priority <= current.activity.priority { continue }
            best = (module, activity)
        }
        return best
    }

    /// The first enabled feature that wants the files dragged onto the island.
    var fileReceiver: (any FileReceiver)? {
        enabled.lazy.compactMap { $0 as? any FileReceiver }.first(where: \.opensForFiles)
    }

    func module(id: String) -> (any IslandModule)? {
        modules.first { $0.descriptor.id == id }
    }

    /// Resolves a selection that may be empty or refer to a disabled module.
    func selection(for id: String?) -> (any IslandModule)? {
        let enabled = enabled
        return enabled.first { $0.descriptor.id == id } ?? enabled.first
    }

    func isEnabled(_ id: String) -> Bool {
        !layout.disabledIDs.contains(id)
    }

    func setEnabled(_ isEnabled: Bool, id: String) {
        setEnabled(isEnabled, ids: [id])
    }

    func setEnabled(_ isEnabled: Bool, ids: Set<String>) {
        let known = ids.intersection(modules.map(\.descriptor.id))
        let disabled = isEnabled ? layout.disabledIDs.subtracting(known) : layout.disabledIDs.union(known)
        guard disabled != layout.disabledIDs else { return }
        layout.disabledIDs = disabled
        layoutChanged()
    }

    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        var order = arranged.map(\.descriptor.id)
        order.move(fromOffsets: source, toOffset: destination)
        layout.order = order
        layoutChanged()
    }

    func start() {
        isRunning = true
        updateActivation()
    }

    func stop() {
        isRunning = false
        updateActivation()
    }

    private func layoutChanged() {
        store.save(layout, for: Self.layoutKey)
        updateActivation()
    }

    private func updateActivation() {
        for module in modules {
            let id = module.descriptor.id
            let shouldBeActive = isRunning && isEnabled(id)
            if shouldBeActive, activeIDs.insert(id).inserted {
                module.activate()
            } else if !shouldBeActive, activeIDs.remove(id) != nil {
                module.deactivate()
            }
        }
    }
}
