public struct ModuleDescriptor: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    /// One sentence that helps people decide whether they want the feature.
    public let summary: String
    public let symbolName: String

    public init(id: String, title: String, summary: String = "", symbolName: String) {
        self.id = id
        self.title = title
        self.summary = summary
        self.symbolName = symbolName
    }
}
