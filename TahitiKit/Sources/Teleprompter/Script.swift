import Foundation

struct Script: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    var text: String

    init(id: UUID = UUID(), text: String = "") {
        self.id = id
        self.text = text
    }

    /// The first line with words on it.
    var title: String? {
        text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty }
            .map { String($0.prefix(60)) }
    }

    var wordCount: Int {
        var count = 0
        text.enumerateSubstrings(in: text.startIndex..., options: [.byWords, .substringNotRequired]) { _, _, _, _ in
            count += 1
        }
        return count
    }

    func readingTime(wordsPerMinute: Int) -> TimeInterval {
        Double(wordCount) / Double(max(wordsPerMinute, 1)) * 60
    }
}
