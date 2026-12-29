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

    /// The first line with words, without its marks.
    var title: String? { words.first }

    /// The line after the title.
    var preview: String? { words.dropFirst().first }

    /// Finished and total items, when the note has a checklist.
    var progress: (done: Int, total: Int)? {
        let markers = lines.compactMap(\.marker)
        let done = markers.count { $0 == .done }
        let total = done + markers.count { $0 == .open }
        return total > 0 ? (done, total) : nil
    }

    var tags: [String] { NoteTag.names(in: text) }

    var markdown: String { text.components(separatedBy: "\n").map { NoteLine($0).markdown }.joined(separator: "\n") }

    /// A name for its file, without the characters that paths reserve.
    var fileName: String {
        let name = (title ?? "").components(separatedBy: CharacterSet(charactersIn: "/:\\")).joined(separator: "-")
        return name.isEmpty ? String(localized: "Note") : String(name.prefix(80))
    }

    /// Lines with words, skipping the first ones.
    func lines(after count: Int, limit: Int) -> [NoteLine] {
        Array(lines.lazy.filter { !$0.plainContent.isEmpty }.dropFirst(count).prefix(limit))
    }

    private var lines: some Collection<NoteLine> {
        text.split(whereSeparator: \.isNewline).lazy.map { NoteLine(String($0)) }
    }

    private var words: some Collection<String> {
        lines.map(\.plainContent).filter { !$0.isEmpty }
    }
}

struct NotesSettings: Codable, Equatable, Sendable {
    static let fontSizes = 11.0 ... 20.0

    var fontSize = 13.0
}
