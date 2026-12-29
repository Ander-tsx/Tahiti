/// User-defined order and visibility. Unknown modules are appended in their default order.
public struct ModuleLayout: Codable, Equatable, Sendable {
    public var order: [String]
    public var disabledIDs: Set<String>

    public init(order: [String] = [], disabledIDs: Set<String> = []) {
        self.order = order
        self.disabledIDs = disabledIDs
    }

    public func arranged(_ ids: [String]) -> [String] {
        let known = order.filter(ids.contains)
        return known + ids.filter { !known.contains($0) }
    }

    public func enabled(_ ids: [String]) -> [String] {
        arranged(ids).filter { !disabledIDs.contains($0) }
    }
}
