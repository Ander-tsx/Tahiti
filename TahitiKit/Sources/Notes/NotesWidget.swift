import SwiftUI
import TahitiUI

struct NotesWidget: View {
    let controller: NotesController
    let size: WidgetSize

    var body: some View {
        if let note = controller.visibleNotes.first {
            if size == .large { list } else { page(note) }
        } else {
            Button(action: controller.openNewNote) {
                WidgetMessage(symbolName: "square.and.pencil", title: "New Note")
            }
            .buttonStyle(.plain)
        }
    }

    private func page(_ note: Note) -> some View {
        Button { controller.open(note.id) } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: note.title ?? String(localized: "New Note"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(IslandPalette.primary)
                    .lineLimit(1)
                    .padding(.trailing, size == .medium ? 24 : 0)
                ForEach(
                    Array(note.lines(after: 1, limit: size.rows == 1 ? 3 : 8).enumerated()),
                    id: \.offset
                ) { _, line in
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        if let marker = line.marker { symbol(for: marker) }
                        Text(verbatim: line.plainContent)
                            .strikethrough(line.marker == .done)
                            .lineLimit(1)
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(line.marker == .done ? IslandPalette.tertiary : IslandPalette.secondary)
                }
            }
            .widgetPadding()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            if size == .medium { newButton.padding(6) }
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Notes")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(IslandPalette.primary)
                Spacer()
                newButton
            }
            .padding(.leading, 9)
            ForEach(controller.visibleNotes.prefix(3)) { note in
                NoteRow(note: note, isSelected: false) { controller.open(note.id) }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var newButton: some View {
        Button("New Note", systemImage: "square.and.pencil", action: controller.openNewNote)
            .buttonStyle(IslandIconButtonStyle(size: CGSize(width: 26, height: 24)))
            .font(.system(size: 12))
            .help("New Note")
    }

    @ViewBuilder private func symbol(for marker: NoteLine.Marker) -> some View {
        switch marker {
        case .open: Image(systemName: "circle").font(.system(size: 9))
        case .done: Image(systemName: "checkmark.circle.fill").font(.system(size: 9))
        case .bullet, .number: Text(verbatim: marker.text.trimmingCharacters(in: .whitespaces))
        }
    }
}
