import SwiftUI
import TahitiUI

struct ActionEditor: View {
    @State var draft: ActionDraft
    let store: QuickActionsStore
    /// Reported by the store on save; cleared when the shortcut changes.
    @State var conflict: ActionDraft.Problem?
    @State private var hasEdited = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section { ActionTargetFields(draft: $draft, library: ShortcutLibrary(system: store.system)) } header: {
                    header
                }
                ActionAppearanceSection(draft: $draft)
                Section {
                    LabeledContent("Keyboard shortcut") { HotKeyRecorder(combo: $draft.shortcut) }
                } footer: {
                    Text("Works from any app.").foregroundStyle(.secondary).frame(
                        maxWidth: .infinity,
                        alignment: .leading
                    )
                }
            }
            .formStyle(.grouped)
            Divider()
            footer
        }
        .frame(width: 460, height: 540)
        .onChange(of: draft) { hasEdited = true }
        .onChange(of: draft.shortcut) { conflict = nil }
        .onAppear(perform: store.beginEditing)
        .onDisappear(perform: store.endEditing)
    }

    private var header: some View {
        HStack(spacing: 12) {
            if let target = draft.target {
                ActionIcon(target: target, symbolName: draft.symbolName, tint: draft.tint, size: 44)
            } else {
                Image(systemName: draft.kind.symbolName)
                    .font(.system(size: 22))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
            }
            VStack(alignment: .leading) {
                Text(verbatim: title).font(.headline)
                Text(draft.kind.title).font(.subheadline).fontWeight(.regular).foregroundStyle(.secondary)
            }
        }
        .padding(.bottom, 6)
    }

    private var title: String {
        if !draft.name.isEmpty { return draft.name }
        return draft.target?.defaultTitle ?? String(localized: "New Action")
    }

    private var footer: some View {
        HStack {
            if let problem = conflict ?? (hasEdited ? draft.problem : nil) { ProblemLabel(problem: problem) }
            Spacer()
            Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
            Button(draft.isNew ? "Add" : "Save", action: save)
                .keyboardShortcut(.defaultAction)
                .disabled(draft.action == nil)
        }
        .padding(16)
    }

    private func save() {
        guard let action = draft.action else { return }
        conflict = store.save(action)
        if conflict == nil { dismiss() }
    }
}

struct ProblemLabel: View {
    let problem: ActionDraft.Problem

    var body: some View {
        Label {
            Text(verbatim: problem.message)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        }
        .font(.callout)
    }
}
