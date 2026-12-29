/// User-defined order and visibility. New modules go last, or first when they come before all others by default.
public struct ModuleLayout: Codable, Equatable, Sendable {
    public var order: [String]
    public var disabledIDs: Set<String>

    public init(order: [String] = [], disabledIDs: Set<String> = []) {
        self.order = order
        self.disabledIDs = disabledIDs
    }

    public func arranged(_ ids: [String]) -> [String] {
        let known = order.filter(ids.contains)
        let leading = ids.prefix { !known.contains($0) }
        return leading + known + ids.dropFirst(leading.count).filter { !known.contains($0) }
    }

    public func enabled(_ ids: [String]) -> [String] {
        arranged(ids).filter { !disabledIDs.contains($0) }
    }
}
