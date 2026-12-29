import SwiftUI

struct MediaSettingsView: View {
    @Bindable var module: MediaModule

    var body: some View {
        Form {
            if module.isUnavailable {
                Section {
                    LabeledContent {
                        Button("Try Again", action: module.reconnect)
                    } label: {
                        Label("Media controls are unavailable", systemImage: "exclamationmark.triangle")
                    }
                }
            }
            Section {
                Toggle(isOn: $module.settings.showsLiveActivity) {
                    Text("Show in the closed island")
                    Text("Displays the artwork while something plays and for a moment after you pause.")
                }
                Toggle("Announce track changes", isOn: $module.settings.announcesTrackChanges)
            }
            Section {
                Toggle(isOn: $module.settings.showsLyrics) {
                    Text("Show lyrics")
                    Text("Follows the song line by line when timed lyrics exist.")
                }
                Toggle("Show the current line under the closed island", isOn: $module.settings.showsLyricsWhenClosed)
                    .disabled(!module.settings.showsLyrics || !module.settings.showsLiveActivity)
            } header: {
                Text("Lyrics")
            } footer: {
                Text("""
                While this is on, the title, artist, album and length of each song are sent to lrclib.net to find \
                its lyrics.
                """)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Section {
                ForEach(module.settings.ignoredAppIDs, id: \.self) { id in
                    IgnoredAppRow(id: id, app: module.apps.app(withID: id)) {
                        module.settings.ignoredAppIDs.removeAll { $0 == id }
                    }
                }
                AddIgnoredAppMenu(module: module)
            } header: {
                Text("Ignored Apps")
            } footer: {
                Text("Media from these apps never appears in the island.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
    }
}

private struct IgnoredAppRow: View {
    let id: String
    let app: SourceApp?
    let onRemove: () -> Void

    var body: some View {
        LabeledContent {
            Button("Remove", systemImage: "minus.circle.fill", action: onRemove)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Remove")
        } label: {
            HStack(spacing: 8) {
                if let app {
                    Image(nsImage: app.icon)
                        .resizable()
                        .frame(width: 20, height: 20)
                }
                Text(verbatim: app?.name ?? id)
            }
        }
    }
}

private struct AddIgnoredAppMenu: View {
    let module: MediaModule

    var body: some View {
        Menu("Add App") {
            ForEach(module.apps.runningApps().filter { !module.settings.ignoredAppIDs.contains($0.id) }) { app in
                Button {
                    module.settings.ignoredAppIDs.append(app.id)
                } label: {
                    Image(nsImage: app.icon)
                    Text(verbatim: app.name)
                }
            }
        }
        .fixedSize()
    }
}
