import Foundation

/// Splits a byte stream into lines, keeping the unfinished tail for the next chunk.
struct LineBuffer {
    private static let newline = UInt8(ascii: "\n")

    private let maximumLineLength: Int
    private var pending = Data()
    private var isDiscarding = false

    init(maximumLineLength: Int = 32 * 1024 * 1024) {
        self.maximumLineLength = maximumLineLength
    }

    mutating func append(_ chunk: Data) -> [Data] {
        var lines: [Data] = []
        var pieces = chunk.split(separator: Self.newline, omittingEmptySubsequences: false)
        let tail = pieces.popLast() ?? Data()
        for piece in pieces {
            pending.append(piece)
            if !isDiscarding, !pending.isEmpty { lines.append(pending) }
            pending = Data()
            isDiscarding = false
        }
        pending.append(tail)
        if pending.count > maximumLineLength {
            pending = Data()
            isDiscarding = true
        }
        return lines
    }
}
