import Foundation
import UniformTypeIdentifiers

/// Families of files that share a set of possible conversions.
enum FileKind: String, CaseIterable, Sendable {
    case image, pdf, document, table, audio, video

    private static let extensions: [FileKind: Set<String>] = [
        .document: ["txt", "text", "md", "markdown", "rtf", "rtfd", "doc", "docx", "odt", "html", "htm", "webarchive"],
        .table: ["csv", "tsv", "json", "plist"],
        // macOS cannot open these by itself, so they need ffmpeg.
        .audio: ["ogg", "oga", "opus", "wma"],
        .video: ["mkv", "webm", "avi", "wmv", "flv", "mpg", "mpeg", "ts"],
    ]
    private static let types: [(UTType, FileKind)] = [
        (.pdf, .pdf), (.image, .image), (.audio, .audio), (.movie, .video),
    ]

    init?(_ url: URL) {
        let name = url.pathExtension.lowercased()
        let listed = Self.extensions.first { $0.value.contains(name) }?.key
        let type = UTType(filenameExtension: name)
        guard let kind = listed ?? Self.types.first(where: { type?.conforms(to: $0.0) ?? false })?.1 else { return nil }
        self = kind
    }

    static func needsFFmpeg(_ url: URL) -> Bool {
        let name = url.pathExtension.lowercased()
        return extensions[.audio]?.contains(name) == true || extensions[.video]?.contains(name) == true
    }

    static var openable: [UTType] {
        let listed = extensions.values.joined().compactMap { UTType(filenameExtension: $0) }
        return types.map(\.0) + listed
    }
}
