import SwiftUI

struct QuickActionsSettingsView: View {
    let store: QuickActionsStore
    @State private var draft: ActionDraft?

    var body: some View {
        Form {
            Section {
                if store.actions.isEmpty {
                    Text("No quick actions yet.").foregroundStyle(.secondary)
                }
                ForEach(store.actions) { action in
                    QuickActionRow(action: action, store: store) { draft = ActionDraft(action: action) }
                }
            } header: {
                HStack {
                    Text("Actions")
                    Spacer()
                    addMenu
                }
            } footer: {
                Text(
                    "You can also drop apps, files and links onto the island, and drag tiles to reorder them."
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
        .task { await store.refreshFiles() }
        .sheet(item: $draft) { ActionEditor(draft: $0, store: store) }
    }

    private var addMenu: some View {
        Menu("Add", systemImage: "plus") {
            ForEach(ActionKind.allCases) { kind in
                Button(kind.title, systemImage: kind.symbolName) { draft = ActionDraft(kind: kind) }
            }
        }
        .fixedSize()
    }
}

private struct QuickActionRow: View {
    let action: QuickAction
    let store: QuickActionsStore
    let edit: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            ActionIcon(action, size: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: action.title).lineLimit(1)
                detail.font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 8)
            if let shortcut = action.shortcut {
                Text(verbatim: shortcut.displayString).foregroundStyle(.secondary)
            }
            Button("Edit", action: edit)
            Menu("More", systemImage: "ellipsis.circle") {
                Button("Move Up") { store.move(action.id, by: -1) }
                    .disabled(store.actions.first?.id == action.id)
                Button("Move Down") { store.move(action.id, by: 1) }
                    .disabled(store.actions.last?.id == action.id)
                Divider()
                Button("Remove", role: .destructive) { store.delete(action.id) }
            }
            .labelStyle(.iconOnly)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
    }

    @ViewBuilder private var detail: some View {
        if store.missingIDs.contains(action.id) {
            warning("Can’t be found. Edit it to choose it again.")
        } else if store.unavailableShortcutIDs.contains(action.id) {
            warning("Its keyboard shortcut is used by another app.")
        } else {
            switch action.target {
            case let .website(url): Text(verbatim: url.absoluteString)
            case let .command(command): Text(verbatim: command.script).monospaced()
            case let .file(file): Text(verbatim: (file.path as NSString).abbreviatingWithTildeInPath)
            default: Text(action.target.kind.title)
            }
        }
    }

    private func warning(_ message: LocalizedStringKey) -> some View {
        Text("\(Image(systemName: "exclamationmark.triangle.fill")) \(Text(message))").foregroundStyle(.orange)
    }
}
