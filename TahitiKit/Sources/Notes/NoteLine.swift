import Foundation

/// One line of a note: its depth, its list marker and what follows.
///
/// Lists are ordinary characters, so a note stays readable anywhere it is pasted.
struct NoteLine: Equatable {
    enum Marker: Equatable {
        case open, done, bullet
        case number(Int)

        var text: String {
            switch self {
            case .open: "☐ "
            case .done: "☑ "
            case .bullet: "• "
            case let .number(value): "\(value). "
            }
        }

        /// The marker of the item after this one.
        var next: Marker {
            switch self {
            case .open, .done: .open
            case .bullet: .bullet
            case let .number(value): .number(value + 1)
            }
        }

        var isCheckbox: Bool { self == .open || self == .done }
    }

    static let maxIndent = 4

    var indent = 0
    var marker: Marker?
    var content: String

    init(_ line: String) {
        let body = line.drop { $0 == "\t" }
        for candidate in [Marker.open, .done, .bullet] where body.hasPrefix(candidate.text) {
            marker = candidate
        }
        let digits = body.prefix { $0.isASCII && $0.isNumber }
        if digits.count <= 3, let value = Int(digits), body.hasPrefix("\(value). ") { marker = .number(value) }
        if let marker {
            indent = line.count - body.count
            content = String(body.dropFirst(marker.text.count))
        } else {
            content = line
        }
    }

    /// The characters before the content.
    var prefix: String { String(repeating: "\t", count: indent) + (marker?.text ?? "") }

    var text: String { prefix + content }

    /// 1 for "# Title", 2 for "## Title" and so on.
    var headingLevel: Int? {
        let level = content.prefix { $0 == "#" }.count
        return marker == nil && 1 ... 3 ~= level && content.dropFirst(level).first == " " ? level : nil
    }

    /// The words alone, for titles and previews.
    var plainContent: String {
        let words = headingLevel.map { String(content.dropFirst($0 + 1)) } ?? content
        return NoteStyle.all.reduce(words) { $1.removed(from: $0) }.trimmingCharacters(in: .whitespaces)
    }

    var markdown: String {
        let indentation = String(repeating: "    ", count: indent)
        return switch marker {
        case .open: "\(indentation)- [ ] \(content)"
        case .done: "\(indentation)- [x] \(content)"
        case .bullet: "\(indentation)- \(content)"
        case .number, nil: indentation + (marker?.text ?? "") + content
        }
    }
}
