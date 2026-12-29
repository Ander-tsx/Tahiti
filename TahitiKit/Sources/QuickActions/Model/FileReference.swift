import Foundation

/// A file that can be found again after it is renamed or moved.
struct FileReference: Codable, Equatable, Sendable {
    let path: String
    let bookmark: Data?

    init(url: URL) {
        path = url.standardizedFileURL.path(percentEncoded: false)
        bookmark = try? url.bookmarkData()
    }

    var url: URL { URL(filePath: path) }

    var displayName: String {
        FileManager.default.displayName(atPath: path)
    }

    /// Nil when the file is gone. The path wins over the bookmark because app updates often replace the
    /// original, leaving the bookmark pointing at the old copy. May block on slow volumes.
    func resolved() -> Self? {
        if FileManager.default.fileExists(atPath: path) { return self }
        var isStale = false
        guard let bookmark,
              let url = try? URL(
                  resolvingBookmarkData: bookmark, options: [.withoutUI, .withoutMounting],
                  bookmarkDataIsStale: &isStale
              ),
              FileManager.default.fileExists(atPath: url.path(percentEncoded: false)),
              url.pathComponents.allSatisfy({ $0 != ".Trash" && $0 != ".Trashes" })
        else { return nil }
        return Self(url: url)
    }
}
