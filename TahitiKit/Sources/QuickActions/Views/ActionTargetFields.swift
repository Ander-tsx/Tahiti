import SwiftUI
import UniformTypeIdentifiers

/// The part of the editor that depends on the kind of action.
struct ActionTargetFields: View {
    @Binding var draft: ActionDraft
    let library: ShortcutLibrary
    @State private var isChoosingFile = false

    var body: some View {
        switch draft.kind {
        case .application, .file: fileField
        case .website:
            TextField("Address", text: $draft.address, prompt: Text(verbatim: "example.com"))
                .autocorrectionDisabled()
        case .shortcut: ShortcutPicker(selection: $draft.shortcutName, library: library)
        case .command: commandFields
        case .system: systemFields
        }
    }

    private var fileField: some View {
        LabeledContent(draft.kind == .application ? "App" : "File or folder") {
            HStack {
                if let file = draft.file {
                    Text(verbatim: file.displayName).lineLimit(1).truncationMode(.middle)
                }
                Button("Choose…") { isChoosingFile = true }
            }
        }
        .fileImporter(
            isPresented: $isChoosingFile,
            allowedContentTypes: draft.kind == .application ? [.applicationBundle] : [.item, .folder]
        ) { result in
            if let url = try? result.get() { draft.file = FileReference(url: url) }
        }
        .fileDialogDefaultDirectory(draft.kind == .application ? .applicationDirectory : .homeDirectory)
    }

    @ViewBuilder private var commandFields: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Command")
            TextEditor(text: $draft.command.script)
                .font(.system(.body, design: .monospaced))
                .autocorrectionDisabled()
                .scrollContentBackground(.hidden)
                .padding(6)
                .frame(height: 84)
                .background(.background, in: .rect(cornerRadius: 6))
                .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
                .accessibilityLabel("Command")
            Text("Runs exactly as written, with zsh, as you. Only add commands you trust.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        Picker("Stop after", selection: $draft.command.timeout) {
            ForEach(ShellCommand.timeoutOptions, id: \.self) { Text(verbatim: ActionOutcome.format($0)).tag($0) }
        }
    }

    @ViewBuilder private var systemFields: some View {
        Picker("Action", selection: $draft.systemAction) {
            ForEach(SystemAction.allCases.filter { $0 != .lockScreen || ScreenLock.isAvailable }) { action in
                Text(verbatim: action.title).tag(action)
            }
        }
        if let app = draft.systemAction.controlledApp {
            Text("The first time, macOS asks whether Tahiti may control \(app).")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}

private struct ShortcutPicker: View {
    @Binding var selection: String
    let library: ShortcutLibrary
    @State private var names: [String]?
    @State private var hasFailed = false

    var body: some View {
        Group {
            if let names, !names.isEmpty || !selection.isEmpty {
                Picker("Shortcut", selection: $selection) {
                    if selection.isEmpty { Text("Choose…").tag("") }
                    ForEach(names, id: \.self) { Text(verbatim: $0).tag($0) }
                    if !selection.isEmpty, !names.contains(selection) {
                        Text("\(selection) (not found)").tag(selection)
                    }
                }
            } else if names != nil || hasFailed {
                LabeledContent(hasFailed ? "Couldn’t load your shortcuts." : "You don’t have any shortcuts yet.") {
                    Button("Open Shortcuts") {
                        NSWorkspace.shared.open(URL(filePath: "/System/Applications/Shortcuts.app"))
                    }
                    Button("Try Again") { Task { await load() } }
                }
            } else {
                LabeledContent("Shortcut") { ProgressView().controlSize(.small) }
            }
        }
        .task { await load() }
    }

    private func load() async {
        hasFailed = false
        names = nil
        names = await library.names()
        hasFailed = names == nil
    }
}
