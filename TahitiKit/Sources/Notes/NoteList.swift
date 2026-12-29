import Foundation

/// Lists are ordinary characters at the start of a line, so a note stays readable anywhere it is pasted.
enum NoteList {
    enum Marker: String, CaseIterable {
        case open = "☐ "
        case done = "☑ "
        case bullet = "• "
    }

    struct Edit: Equatable {
        var range: NSRange
        var replacement: String
        var selection: NSRange
    }

    /// What people type to start a list, and what it becomes.
    private static let shorthands: [String: Marker] = [
        "-": .bullet,
        "*": .bullet,
        "[]": .open,
        "[ ]": .open,
        "[x]": .done,
    ]
    private static let markerLength = 2

    static func marker(of line: String) -> Marker? {
        Marker.allCases.first { line.hasPrefix($0.rawValue) }
    }

    static func content(of line: String) -> String {
        marker(of: line).map { String(line.dropFirst($0.rawValue.count)) } ?? line
    }

    /// Continues the list on the next line, or ends it when the item is empty.
    static func newline(in text: NSString, selection: NSRange) -> Edit? {
        let line = contentRange(ofLineAt: selection.location, in: text)
        guard let marker = marker(of: text.substring(with: line)),
              selection.location >= line.location + markerLength else { return nil }
        if line.length == markerLength, selection.length == 0 {
            return Edit(range: line, replacement: "", selection: NSRange(location: line.location, length: 0))
        }
        let next = "\n" + (marker == .done ? Marker.open : marker).rawValue
        let caret = selection.location + next.utf16.count
        return Edit(range: selection, replacement: next, selection: NSRange(location: caret, length: 0))
    }

    /// Turns a shorthand into its marker when a space follows it.
    static func space(in text: NSString, selection: NSRange) -> Edit? {
        let line = contentRange(ofLineAt: selection.location, in: text)
        let typed = NSRange(location: line.location, length: selection.location - line.location)
        guard selection.length == 0,
              let marker = shorthands[text.substring(with: typed).lowercased()] else { return nil }
        let caret = line.location + markerLength
        return Edit(range: typed, replacement: marker.rawValue, selection: NSRange(location: caret, length: 0))
    }

    /// Checks or unchecks the item whose box is at this character.
    static func toggle(at index: Int, in text: NSString) -> Edit? {
        guard index < text.length else { return nil }
        let line = contentRange(ofLineAt: index, in: text)
        guard index == line.location, let marker = marker(of: text.substring(with: line)), marker != .bullet else {
            return nil
        }
        return Edit(
            range: NSRange(location: line.location, length: markerLength),
            replacement: (marker == .open ? Marker.done : .open).rawValue, selection: NSRange(
                location: index,
                length: 0
            )
        )
    }

    /// Makes the selected lines a checklist, or ordinary lines again when they already are one.
    static func toggleChecklist(in text: NSString, selection: NSRange) -> Edit {
        let block = text.lineRange(for: selection)
        var lines = text.substring(with: block).components(separatedBy: "\n")
        let hasLastBreak = lines.count > 1 && lines.last?.isEmpty ?? false
        if hasLastBreak { lines.removeLast() }
        let isChecklist = lines.allSatisfy { [.open, .done].contains(marker(of: $0)) }
        let changed = lines.map { line in
            if isChecklist { return content(of: line) }
            return marker(of: line) == .done ? line : Marker.open.rawValue + content(of: line)
        }
        let replacement = changed.joined(separator: "\n") + (hasLastBreak ? "\n" : "")
        let end = block.location + replacement.utf16.count - (hasLastBreak ? 1 : 0)
        return Edit(range: block, replacement: replacement, selection: NSRange(location: end, length: 0))
    }

    private static func contentRange(ofLineAt index: Int, in text: NSString) -> NSRange {
        var start = 0
        var end = 0
        text.getLineStart(&start, end: nil, contentsEnd: &end, for: NSRange(location: index, length: 0))
        return NSRange(location: start, length: end - start)
    }
}
