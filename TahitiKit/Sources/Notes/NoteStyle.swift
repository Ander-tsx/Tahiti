import Foundation

/// Emphasis inside a line, written like in Markdown.
struct NoteStyle: Sendable {
    let delimiter: String
    /// Group 1 is the text without its delimiters.
    let expression: NSRegularExpression?

    static let bold = NoteStyle("**", #"\*\*([^\s*](?:[^*\n]*[^\s*])?)\*\*"#)
    static let italic = NoteStyle("*", #"(?<![*\w])\*([^\s*](?:[^*\n]*[^\s*])?)\*(?![*\w])"#)
    static let strikethrough = NoteStyle("~~", #"~~([^\s~](?:[^~\n]*[^\s~])?)~~"#)
    static let code = NoteStyle("`", #"`([^`\n]+)`"#)
    static let all = [bold, italic, strikethrough, code]

    private init(_ delimiter: String, _ pattern: String) {
        self.delimiter = delimiter
        expression = try? NSRegularExpression(pattern: pattern)
    }

    func matches(in text: String) -> [NSTextCheckingResult] {
        expression?.matches(in: text, range: NSRange(location: 0, length: text.utf16.count)) ?? []
    }

    func removed(from text: String) -> String {
        let range = NSRange(location: 0, length: text.utf16.count)
        return expression?.stringByReplacingMatches(in: text, range: range, withTemplate: "$1") ?? text
    }
}

/// Words such as #ideas, which group notes.
enum NoteTag {
    private static let expression = try? NSRegularExpression(pattern: #"(?<![\w#/&])#(\p{L}[\p{L}\p{N}_-]*)"#)

    static func ranges(in text: String) -> [NSRange] {
        matches(in: text).map(\.range)
    }

    /// In the order of the text, each one once, without the # and in lowercase.
    static func names(in text: String) -> [String] {
        var seen: Set<String> = []
        return matches(in: text)
            .map { (text as NSString).substring(with: $0.range(at: 1)).lowercased() }
            .filter { seen.insert($0).inserted }
    }

    private static func matches(in text: String) -> [NSTextCheckingResult] {
        expression?.matches(in: text, range: NSRange(location: 0, length: text.utf16.count)) ?? []
    }
}
