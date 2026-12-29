public struct ModuleRegistry: Sendable {
    public private(set) var modules: [ModuleDescriptor] = []
    public private(set) var disabledIDs: Set<ModuleDescriptor.ID>

    public init(disabledIDs: Set<ModuleDescriptor.ID> = []) {
        self.disabledIDs = disabledIDs
    }

    public var enabledModules: [ModuleDescriptor] {
        modules.filter { !disabledIDs.contains($0.id) }
    }

    public mutating func register(_ module: ModuleDescriptor) {
        guard !modules.contains(where: { $0.id == module.id }) else { return }
        modules.append(module)
    }

    public mutating func setEnabled(_ isEnabled: Bool, id: ModuleDescriptor.ID) {
        if isEnabled {
            disabledIDs.remove(id)
        } else {
            disabledIDs.insert(id)
        }
    }
}
