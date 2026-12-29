import SwiftUI
import TahitiUI

struct NoteToolbar: View {
    @Bindable var controller: NotesController
    let note: Note
    let actions: NoteEditorActions

    var body: some View {
        HStack(spacing: 2) {
            Button(
                controller.isListHidden ? "Show List" : "Hide List", systemImage: "sidebar.left"
            ) {
                withAnimation(IslandMotion.content) { controller.isListHidden.toggle() }
            }
            .help(controller.isListHidden ? "Show List" : "Hide List")
            Button("Checklist", systemImage: "checklist") { actions.toggleList(.checklist) }
                .help("Checklist")
            formatMenu
            Button(note.isPinned ? "Unpin" : "Pin", systemImage: note.isPinned ? "pin.fill" : "pin") {
                controller.togglePin(note.id)
            }
            .help(note.isPinned ? "Unpin" : "Pin")
            Button("Copy", systemImage: "doc.on.doc") { controller.copy(note) }
                .help("Copy")
                .disabled(note.isEmpty)
            moreMenu
            Spacer()
            if controller.isListHidden {
                Button("New Note", systemImage: "square.and.pencil") { controller.addNote() }
                    .help("New Note")
            }
            Text(note.modified, format: .relative(presentation: .named))
                .font(.system(size: 11))
                .foregroundStyle(IslandPalette.secondary)
                .padding(.trailing, 6)
        }
        .buttonStyle(IslandIconButtonStyle(size: CGSize(width: 28, height: 24)))
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .font(.system(size: 12))
    }

    private var formatMenu: some View {
        Menu("Format", systemImage: "textformat") {
            Button("Heading") { actions.toggleHeading() }
            Button("Bold") { actions.toggle(.bold) }
            Button("Italic") { actions.toggle(.italic) }
            Button("Strikethrough") { actions.toggle(.strikethrough) }
            Button("Code") { actions.toggle(.code) }
            Divider()
            Button("Bulleted List") { actions.toggleList(.bullets) }
            Button("Numbered List") { actions.toggleList(.numbers) }
            Button("Checklist") { actions.toggleList(.checklist) }
        }
        .fixedSize()
        .help("Format")
    }

    private var moreMenu: some View {
        Menu("More", systemImage: "ellipsis") {
            Group {
                ShareLink("Share…", item: note.markdown)
                Button("Save as Markdown…") { controller.export(note) }
                Button("Duplicate") { controller.duplicate(note) }
            }
            .disabled(note.isEmpty)
            Button("Remove Completed Items") { controller.removeCompleted() }
                .disabled(note.progress.map { $0.done == 0 } ?? true)
            Divider()
            Button("New Note from Clipboard") {
                if let text = controller.clipboardText { controller.addNote(text) }
            }
            Divider()
            Button("Delete", role: .destructive) { controller.delete(note.id) }
        }
        .fixedSize()
        .help("More")
    }
}
