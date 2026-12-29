import Foundation

/// Every representation of a copy, in the order the source app offered them.
struct ClipboardPayload: Codable, Equatable, Sendable {
    struct Representation: Codable, Equatable, Sendable {
        let type: String
        let data: Data
    }

    /// One entry per pasteboard item. Copying several files produces several entries.
    let entries: [[Representation]]

    var byteCount: Int {
        entries.joined().reduce(0) { $0 + $1.data.count }
    }

    func data(ofType types: [String]) -> Data? {
        for type in types {
            if let match = entries.joined().first(where: { $0.type == type }) { return match.data }
        }
        return nil
    }

    static func plainText(_ text: String) -> Self {
        Self(entries: [[Representation(type: ClipboardTypes.utf8Text, data: Data(text.utf8))]])
    }
}
