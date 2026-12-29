import Foundation

/// What typing and the format menu do to the text. Every function returns the change instead of making it.
enum NoteList {
    struct Edit: Equatable {
        var range: NSRange
        var replacement: String
        var selection: NSRange
    }

    enum Kind { case checklist, bullets, numbers }

    /// What people type to start a list, and what it becomes.
    private static let shorthands: [String: NoteLine.Marker] = [
        "-": .bullet, "*": .bullet, "[]": .open, "[ ]": .open, "[x]": .done,
    ]

    /// Continues the list on the next line. An empty item moves out one level, or ends the list.
    static func newline(in text: NSString, selection: NSRange) -> Edit? {
        let range = contentRange(ofLineAt: selection.location, in: text)
        let line = NoteLine(text.substring(with: range))
        guard let marker = line.marker, selection.location >= range.location + line.prefix.utf16.count else {
            return nil
        }
        if line.content.isEmpty, selection.length == 0 {
            let replacement = line.indent > 0 ? String(repeating: "\t", count: line.indent - 1) + marker.text : ""
            return Edit(
                range: range,
                replacement: replacement,
                selection: caret(range.location + replacement.utf16.count)
            )
        }
        let next = "\n" + String(repeating: "\t", count: line.indent) + marker.next.text
        return Edit(range: selection, replacement: next, selection: caret(selection.location + next.utf16.count))
    }

    /// Turns a shorthand into its marker when a space follows it.
    static func space(in text: NSString, selection: NSRange) -> Edit? {
        let line = contentRange(ofLineAt: selection.location, in: text)
        let typed = text.substring(with: NSRange(location: line.location, length: selection.location - line.location))
        let indentation = typed.prefix { $0 == "\t" }
        guard selection.length == 0, let marker = shorthands[typed.dropFirst(indentation.count).lowercased()] else {
            return nil
        }
        let range = NSRange(
            location: line.location + indentation.utf16.count, length: typed.utf16.count - indentation.utf16.count
        )
        let end = range.location + marker.text.utf16.count
        return Edit(range: range, replacement: marker.text, selection: caret(end))
    }

    /// Checks or unchecks the item whose box is at this character.
    static func toggle(at index: Int, in text: NSString) -> Edit? {
        guard index < text.length else { return nil }
        let range = contentRange(ofLineAt: index, in: text)
        let line = NoteLine(text.substring(with: range))
        guard let marker = line.marker, marker.isCheckbox, index == range.location + line.indent else { return nil }
        let changed: NoteLine.Marker = marker == .open ? .done : .open
        return Edit(
            range: NSRange(location: index, length: marker.text.utf16.count), replacement: changed.text,
            selection: caret(index)
        )
    }

    /// Makes the selected lines a list, or ordinary lines again when they already are that list.
    static func toggleList(_ kind: Kind, in text: NSString, selection: NSRange) -> Edit {
        var number = 0
        return changeLines(in: text, selection: selection) { lines in
            let isList = lines.allSatisfy { $0.marker.map { kind.contains($0) } ?? false }
            return lines.map { line in
                var line = line
                number += 1
                if isList {
                    line.marker = nil
                    line.indent = 0
                } else if !(line.marker.map { kind.contains($0) } ?? false) || kind == .numbers {
                    line.marker = kind.marker(number)
                }
                return line
            }
        }
    }

    static func toggleHeading(in text: NSString, selection: NSRange) -> Edit {
        changeLines(in: text, selection: selection) { lines in
            let isHeading = lines.allSatisfy { $0.headingLevel != nil }
            return lines.map { line in
                let words = line.headingLevel.map { String(line.content.dropFirst($0 + 1)) } ?? line.content
                return NoteLine(isHeading ? words : "# " + words)
            }
        }
    }

    /// Moves list items one level in or out. Other lines have no levels.
    static func indent(by change: Int, in text: NSString, selection: NSRange) -> Edit? {
        let block = text.substring(with: text.lineRange(for: selection))
        guard block.split(separator: "\n").contains(where: { NoteLine(String($0)).marker != nil }) else { return nil }
        return changeLines(in: text, selection: selection) { lines in
            lines.map { line in
                var line = line
                if line.marker != nil { line.indent = min(max(line.indent + change, 0), NoteLine.maxIndent) }
                return line
            }
        }
    }

    /// Emphasizes the selection, or removes the emphasis around it.
    static func toggle(_ style: NoteStyle, in text: NSString, selection: NSRange) -> Edit {
        let mark = style.delimiter
        let length = mark.utf16.count
        let selected = text.substring(with: selection)
        for match in style.matches(in: text as String) {
            let inner = match.range(at: 1)
            guard match.range.location <= selection.location, NSMaxRange(selection) <= NSMaxRange(match.range) else {
                continue
            }
            let start = min(max(selection.location - length, inner.location - length), NSMaxRange(inner) - length)
            return Edit(
                range: match.range, replacement: text.substring(with: inner),
                selection: NSRange(location: start, length: min(selection.length, NSMaxRange(inner) - length - start))
            )
        }
        return Edit(
            range: selection, replacement: mark + selected + mark,
            selection: NSRange(location: selection.location + length, length: selection.length)
        )
    }

    static func removingCompleted(in text: String) -> String {
        text.components(separatedBy: "\n").filter { NoteLine($0).marker != .done }.joined(separator: "\n")
    }

    /// Makes the numbers of the list around the caret follow each other again.
    static func renumbering(in text: NSString, selection: NSRange) -> Edit? {
        let lines = (text as String).components(separatedBy: "\n")
        let current = text.substring(to: selection.location).count { $0 == "\n" }
        var first = current
        while first > 0, NoteLine(lines[first - 1]).marker != nil { first -= 1 }
        var last = current
        while last < lines.count - 1, NoteLine(lines[last + 1]).marker != nil { last += 1 }

        var numbers: [Int: Int] = [:]
        var shift = 0
        let changed = (first ... last).map { index -> String in
            var line = NoteLine(lines[index])
            for deeper in numbers.keys where deeper > line.indent { numbers[deeper] = nil }
            guard case let .number(value) = line.marker else {
                numbers[line.indent] = nil
                return lines[index]
            }
            let number = numbers[line.indent].map { $0 + 1 } ?? value
            numbers[line.indent] = number
            line.marker = .number(number)
            if index <= current { shift += line.text.utf16.count - lines[index].utf16.count }
            return line.text
        }
        guard changed != Array(lines[first ... last]) else { return nil }
        let start = lines[..<first].reduce(0) { $0 + $1.utf16.count + 1 }
        let length = lines[first ... last].reduce(-1) { $0 + $1.utf16.count + 1 }
        return Edit(
            range: NSRange(location: start, length: length), replacement: changed.joined(separator: "\n"),
            selection: NSRange(location: selection.location + shift, length: selection.length)
        )
    }

    private static func changeLines(
        in text: NSString, selection: NSRange, _ change: ([NoteLine]) -> [NoteLine]
    ) -> Edit {
        let block = text.lineRange(for: selection)
        var lines = text.substring(with: block).components(separatedBy: "\n")
        let hasLastBreak = lines.count > 1 && lines.last?.isEmpty ?? false
        if hasLastBreak { lines.removeLast() }
        let changed = change(lines.map { NoteLine($0) }).map(\.text)
        let words = changed.joined(separator: "\n")
        // One line keeps its caret; several stay selected.
        let selected = if lines.count == 1 {
            caret(max(block.location, selection.location + words.utf16.count - lines[0].utf16.count))
        } else {
            NSRange(location: block.location, length: words.utf16.count)
        }
        return Edit(range: block, replacement: words + (hasLastBreak ? "\n" : ""), selection: selected)
    }

    private static func caret(_ location: Int) -> NSRange { NSRange(location: location, length: 0) }

    private static func contentRange(ofLineAt index: Int, in text: NSString) -> NSRange {
        var start = 0
        var end = 0
        text.getLineStart(&start, end: nil, contentsEnd: &end, for: NSRange(location: index, length: 0))
        return NSRange(location: start, length: end - start)
    }
}

private extension NoteList.Kind {
    func contains(_ marker: NoteLine.Marker) -> Bool {
        switch (self, marker) {
        case (.checklist, .open), (.checklist, .done), (.bullets, .bullet), (.numbers, .number): true
        default: false
        }
    }

    func marker(_ number: Int) -> NoteLine.Marker {
        switch self {
        case .checklist: .open
        case .bullets: .bullet
        case .numbers: .number(number)
        }
    }
}
