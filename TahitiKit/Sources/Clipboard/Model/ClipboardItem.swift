import Foundation

enum ClipboardKind: String, Codable, Sendable {
    case text, richText, link, color, image, file
}

/// Searchable summary of a copy. The full contents live in `ClipboardStorage`.
struct ClipboardItem: Identifiable, Codable, Equatable, Sendable {
    struct PixelSize: Codable, Equatable, Sendable {
        let width: Int
        let height: Int
    }

    var id = UUID()
    let kind: ClipboardKind
    /// Hash of the visible content, so the same text copied from two apps is one item.
    let fingerprint: String
    /// Beginning of the text, or the file names.
    let text: String
    var filePaths: [String] = []
    var pixelSize: PixelSize?
    let byteCount: Int
    var copiedAt: Date
    var isPinned = false
    var sourceBundleID: String?

    var fileURLs: [URL] {
        filePaths.map { URL(filePath: $0) }
    }

    func matches(_ query: String) -> Bool {
        query.isEmpty || text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }
}

enum ClipboardFilter: CaseIterable, Identifiable {
    case all, pinned, text, links, images, files, colors

    var id: Self { self }

    func includes(_ item: ClipboardItem) -> Bool {
        switch self {
        case .all: true
        case .pinned: item.isPinned
        case .text: item.kind == .text || item.kind == .richText
        case .links: item.kind == .link
        case .images: item.kind == .image
        case .files: item.kind == .file
        case .colors: item.kind == .color
        }
    }
}
