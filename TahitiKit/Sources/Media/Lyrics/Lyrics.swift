import Foundation

enum Lyrics: Equatable, Sendable {
    struct Line: Equatable, Sendable {
        let start: TimeInterval
        /// Empty during instrumental breaks.
        let text: String
    }

    case synced([Line])
    case plain(String)
    case instrumental
}

extension [Lyrics.Line] {
    /// Reads the LRC format, where a line starts with one or more `[minutes:seconds.fraction]` stamps.
    init(lrc: String) {
        var lines: [Lyrics.Line] = []
        for row in lrc.split(whereSeparator: \.isNewline) {
            var rest = row[...]
            var starts: [TimeInterval] = []
            while let match = rest.prefixMatch(of: /\s*\[(\d{1,3}):(\d{1,2}(?:[.:]\d{1,3})?)\]/) {
                let seconds = match.2.replacing(":", with: ".")
                starts.append((Double(match.1) ?? 0) * 60 + (Double(seconds) ?? 0))
                rest = rest[match.range.upperBound...]
            }
            let text = rest.trimmingCharacters(in: .whitespaces)
            lines += starts.map { Lyrics.Line(start: $0, text: text) }
        }
        self = lines.sorted { $0.start < $1.start }
    }

    func index(at position: TimeInterval) -> Int? {
        var low = 0
        var high = count
        while low < high {
            let middle = (low + high) / 2
            if self[middle].start <= position { low = middle + 1 } else { high = middle }
        }
        return low > 0 ? low - 1 : nil
    }
}
