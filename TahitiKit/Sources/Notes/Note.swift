import Foundation

struct Note: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    var text: String
    var isPinned = false
    var modified: Date

    init(id: UUID = UUID(), text: String = "", isPinned: Bool = false, modified: Date = Date()) {
        self.id = id
        self.text = text
        self.isPinned = isPinned
        self.modified = modified
    }

    var isEmpty: Bool { text.allSatisfy(\.isWhitespace) }

    /// The first line with words, without its list marker.
    var title: String? { lines.first }

    /// The line after the title.
    var preview: String? { lines.dropFirst().first }

    /// Finished and total items, when the note has a checklist.
    var progress: (done: Int, total: Int)? {
        let lines = text.split(whereSeparator: \.isNewline)
        let done = lines.count { NoteList.marker(of: String($0)) == .done }
        let total = done + lines.count { NoteList.marker(of: String($0)) == .open }
        return total > 0 ? (done, total) : nil
    }

    private var lines: some Collection<String> {
        text.split(whereSeparator: \.isNewline).lazy
            .map { NoteList.content(of: String($0)).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}

struct NotesSettings: Codable, Equatable, Sendable {
    static let fontSizes = 11.0 ... 20.0

    var fontSize = 13.0
}
