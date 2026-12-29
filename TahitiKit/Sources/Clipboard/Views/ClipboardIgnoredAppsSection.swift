import SwiftUI
import UniformTypeIdentifiers

struct ClipboardIgnoredAppsSection: View {
    @Bindable var store: ClipboardStore
    @State private var isChoosingApp = false

    var body: some View {
        Section {
            ForEach(store.settings.ignoredBundleIDs, id: \.self) { bundleID in
                HStack {
                    IgnoredAppLabel(bundleID: bundleID)
                    Spacer()
                    Button("Remove", systemImage: "minus.circle.fill") {
                        store.settings.ignoredBundleIDs.removeAll { $0 == bundleID }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Remove")
                }
            }
            Button("Add App…") { isChoosingApp = true }
                .fileImporter(isPresented: $isChoosingApp, allowedContentTypes: [.applicationBundle]) { result in
                    guard let url = try? result.get(), let bundleID = Bundle(url: url)?.bundleIdentifier,
                          !store.settings.ignoredBundleIDs.contains(bundleID)
                    else { return }
                    store.settings.ignoredBundleIDs.append(bundleID)
                }
                .fileDialogDefaultDirectory(.applicationDirectory)
        } header: {
            Text("Ignored Apps")
        } footer: {
            SettingsFooter("Nothing you copy while one of these apps is in front is saved.")
        }
    }
}

private struct IgnoredAppLabel: View {
    let bundleID: String

    var body: some View {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        Label {
            if let url {
                Text(verbatim: FileManager.default.displayName(atPath: url.path))
            } else {
                Text(verbatim: bundleID.components(separatedBy: ".").last ?? bundleID)
                Text("Not installed")
            }
        } icon: {
            if let url {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 20, height: 20)
            } else {
                Image(systemName: "app.dashed").foregroundStyle(.secondary).frame(width: 20, height: 20)
            }
        }
    }
}
