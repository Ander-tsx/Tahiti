import SwiftUI
import TahitiUI

struct NotesView: View {
    static let listWidth: CGFloat = 178

    let controller: NotesController
    @State private var actions = NoteEditorActions()

    var body: some View {
        Group {
            if controller.notes.isEmpty {
                VStack(spacing: 0) {
                    IslandEmptyState(
                        symbolName: "note.text", title: "No notes yet",
                        message: "Jot something down. It stays here, on your Mac."
                    )
                    HStack(spacing: 8) {
                        Button("New Note") { controller.addNote() }
                            .buttonStyle(IslandButtonStyle(isProminent: true))
                        if controller.deleted != nil {
                            Button("Undo Delete", action: controller.restoreDeleted)
                                .buttonStyle(IslandButtonStyle())
                        }
                    }
                    .padding(.bottom, 26)
                }
            } else {
                HStack(spacing: IslandMetrics.spacing) {
                    if !controller.isListHidden {
                        NoteSidebar(controller: controller)
                            .frame(width: Self.listWidth)
                            .transition(.opacity)
                    }
                    if let note = controller.selected { page(note) } else { Color.clear }
                }
                .padding(.top, 6)
                .padding(.bottom, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dropDestination(for: String.self) { texts, _ in
            controller.addNote(texts.joined(separator: "\n"))
            return true
        }
        .onDisappear(perform: controller.leaveEditor)
    }

    private func page(_ note: Note) -> some View {
        VStack(spacing: 4) {
            NoteEditor(
                noteID: note.id, text: note.text, fontSize: controller.settings.fontSize,
                focusRequest: controller.focusRequest, actions: actions, onEdit: { controller.edit($0) },
                onOpenLink: { controller.open($0) }, onFocusChange: { controller.setEditing($0) }
            )
            .overlay(alignment: .topLeading) {
                if note.text.isEmpty {
                    Text("Write something. Type - or [] for a list, # for a heading, or a #tag.")
                        .font(.system(size: controller.settings.fontSize))
                        .foregroundStyle(IslandPalette.tertiary)
                        .padding(.vertical, 9)
                        .padding(.horizontal, 12)
                        .allowsHitTesting(false)
                }
            }
            .islandCard()
            NoteToolbar(controller: controller, note: note, actions: actions)
        }
    }
}

private struct NoteSidebar: View {
    @Bindable var controller: NotesController

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                TextField("Search", text: $controller.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(IslandPalette.fill, in: .capsule)
                Button("New Note", systemImage: "square.and.pencil") { controller.addNote() }
                    .buttonStyle(IslandIconButtonStyle(size: CGSize(width: 28, height: 26)))
                    .help("New Note")
            }
            if !controller.tags.isEmpty { tags }
            let notes = controller.visibleNotes
            if notes.isEmpty {
                Text("No results")
                    .font(.system(size: 11))
                    .foregroundStyle(IslandPalette.tertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 2) {
                        ForEach(notes) { note in
                            NoteRow(note: note, isSelected: note.id == controller.selectedID) {
                                controller.select(note.id)
                            }
                            .contextMenu {
                                Button(note.isPinned ? "Unpin" : "Pin") { controller.togglePin(note.id) }
                                Button("Copy") { controller.copy(note) }
                                Button("Delete") { controller.delete(note.id) }
                            }
                        }
                    }
                }
            }
            if controller.deleted != nil {
                Button("Undo Delete", systemImage: "arrow.uturn.backward", action: controller.restoreDeleted)
                    .buttonStyle(IslandButtonStyle())
            }
        }
        .animation(IslandMotion.content, value: controller.deleted)
    }

    private var tags: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(controller.tags, id: \.self) { tag in
                    let isSelected = controller.tag == tag
                    Button {
                        controller.tag = isSelected ? nil : tag
                    } label: {
                        Text(verbatim: "#\(tag)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(isSelected ? IslandPalette.primary : IslandPalette.secondary)
                            .padding(.horizontal, 8)
                            .frame(height: 20)
                            .background(isSelected ? IslandPalette.accent : IslandPalette.fill, in: .capsule)
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }
}

struct NoteRow: View {
    let note: Note
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(note.title ?? String(localized: "New Note"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(IslandPalette.primary)
                    Spacer(minLength: 0)
                    if note.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(IslandPalette.accentTint)
                            .accessibilityLabel("Pinned")
                    }
                }
                Text(verbatim: detail)
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(IslandPalette.secondary)
            }
            .lineLimit(1)
            .padding(.horizontal, 9)
            .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
            .background(
                isSelected ? IslandPalette.fillHover : isHovered ? IslandPalette.fill : .clear,
                in: .rect(cornerRadius: IslandMetrics.controlRadius, style: .continuous)
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var detail: String {
        let progress = note.progress.map { "\($0.done)/\($0.total)" }
        let parts = [progress, note.preview].compactMap(\.self)
        return parts.isEmpty ? note.modified.formatted(date: .abbreviated, time: .omitted) : parts
            .joined(separator: "  ")
    }
}
