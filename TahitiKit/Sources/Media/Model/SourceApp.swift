import AppKit

struct SourceApp: Identifiable {
    let id: String
    let name: String
    let icon: NSImage
}

@MainActor
protocol AppDirectory {
    func app(withID id: String) -> SourceApp?
    func runningApps() -> [SourceApp]
    func open(_ id: String)
}

struct WorkspaceAppDirectory: AppDirectory {
    func app(withID id: String) -> SourceApp? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return nil }
        return SourceApp(
            id: id,
            name: FileManager.default.displayName(atPath: url.path).replacing(/\.app$/, with: ""),
            icon: NSWorkspace.shared.icon(forFile: url.path)
        )
    }

    func runningApps() -> [SourceApp] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap(\.bundleIdentifier)
            .compactMap { app(withID: $0) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func open(_ id: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}
