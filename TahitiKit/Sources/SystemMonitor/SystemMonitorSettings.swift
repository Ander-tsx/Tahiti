struct SystemMonitorSettings: Codable, Equatable, Sendable {
    enum Order: String, Codable, CaseIterable, Sendable {
        case processor, memory
    }

    /// Off by default, because it keeps measuring while the island is closed.
    var showsWhenClosed = false
    var order = Order.memory
}
