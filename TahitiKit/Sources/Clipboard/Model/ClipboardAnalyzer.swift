import AppKit
import CryptoKit
import ImageIO

/// Turns raw pasteboard contents into an item. Pure, so it runs off the main thread.
enum ClipboardAnalyzer {
    static let maximumTextLength = 4000

    static func item(for payload: ClipboardPayload, source: String?, date: Date) -> ClipboardItem? {
        let files = filePaths(in: payload)
        if !files.isEmpty { return fileItem(files, payload: payload, source: source, date: date) }
        let text = plainText(in: payload)
        if let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return ClipboardItem(
                kind: kind(of: text, in: payload),
                fingerprint: fingerprint("text", Data(text.utf8)),
                text: String(text.prefix(maximumTextLength)),
                byteCount: payload.byteCount,
                copiedAt: date,
                sourceBundleID: source
            )
        }
        guard let image = payload.data(ofType: ClipboardTypes.images), let size = pixelSize(of: image) else {
            return nil
        }
        return ClipboardItem(
            kind: .image,
            fingerprint: fingerprint("image", image),
            text: "",
            pixelSize: size,
            byteCount: payload.byteCount,
            copiedAt: date,
            sourceBundleID: source
        )
    }

    static func plainText(in payload: ClipboardPayload) -> String? {
        if let data = payload.data(ofType: [ClipboardTypes.utf8Text]) { return String(data: data, encoding: .utf8) }
        if let data = payload.data(ofType: [ClipboardTypes.utf16Text]) { return String(data: data, encoding: .utf16) }
        if let data = payload.data(ofType: [ClipboardTypes.url]) { return String(data: data, encoding: .utf8) }
        guard let data = payload.data(ofType: [ClipboardTypes.rtf]) else { return nil }
        return NSAttributedString(rtf: data, documentAttributes: nil)?.string
    }

    static func link(in text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.utf8.count <= 4096, !trimmed.contains(where: \.isWhitespace),
              let url = URL(string: trimmed), let scheme = url.scheme?.lowercased()
        else { return nil }
        if scheme == "mailto" { return trimmed.contains("@") ? url : nil }
        guard ["http", "https", "ftp"].contains(scheme), url.host()?.isEmpty == false else { return nil }
        return url
    }

    private static func kind(of text: String, in payload: ClipboardPayload) -> ClipboardKind {
        if HexColor(text) != nil { return .color }
        if link(in: text) != nil { return .link }
        return payload.data(ofType: [ClipboardTypes.rtf, ClipboardTypes.html]) == nil ? .text : .richText
    }

    private static func fileItem(
        _ paths: [String], payload: ClipboardPayload, source: String?, date: Date
    ) -> ClipboardItem {
        ClipboardItem(
            kind: .file,
            fingerprint: fingerprint("file", Data(paths.joined(separator: "\0").utf8)),
            text: String(
                paths.map { ($0 as NSString).lastPathComponent }.joined(separator: "\n")
                    .prefix(maximumTextLength)
            ),
            filePaths: paths,
            byteCount: payload.byteCount,
            copiedAt: date,
            sourceBundleID: source
        )
    }

    private static func filePaths(in payload: ClipboardPayload) -> [String] {
        payload.entries.joined().filter { $0.type == ClipboardTypes.fileURL }.compactMap { representation in
            guard let url = URL(dataRepresentation: representation.data, relativeTo: nil), url.isFileURL else {
                return nil
            }
            // Finder may hand out file reference URLs, which are meaningless after a restart.
            return ((url as NSURL).filePathURL ?? url).path(percentEncoded: false)
        }
    }

    private static func pixelSize(of data: Data) -> ClipboardItem.PixelSize? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        return .init(width: width, height: height)
    }

    private static func fingerprint(_ namespace: String, _ data: Data) -> String {
        var hasher = SHA256()
        hasher.update(data: Data(namespace.utf8))
        hasher.update(data: data)
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
