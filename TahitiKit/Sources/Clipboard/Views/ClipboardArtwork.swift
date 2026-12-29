import AppKit
import ImageIO

/// Thumbnails and icons, decoded at display size and kept only while memory allows.
@MainActor
final class ClipboardArtwork {
    private let storage: ClipboardStorage
    private let thumbnails = NSCache<NSUUID, NSImage>()
    private let icons = NSCache<NSString, NSImage>()

    init(storage: ClipboardStorage) {
        self.storage = storage
        thumbnails.countLimit = 60
        icons.countLimit = 100
    }

    func cachedThumbnail(for id: UUID) -> NSImage? {
        thumbnails.object(forKey: id as NSUUID)
    }

    func thumbnail(for id: UUID) async -> NSImage? {
        if let cached = cachedThumbnail(for: id) { return cached }
        guard let data = await storage.payload(for: id)?.data(ofType: ClipboardTypes.images) else { return nil }
        let decoded = await Task.detached(priority: .userInitiated) { Self.decode(data) }.value
        guard let decoded else { return nil }
        let image = NSImage(cgImage: decoded, size: .zero)
        thumbnails.setObject(image, forKey: id as NSUUID)
        return image
    }

    func fileIcon(path: String) -> NSImage {
        cachedIcon(path) { NSWorkspace.shared.icon(forFile: path) }
    }

    func appIcon(bundleID: String) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return fileIcon(path: url.path(percentEncoded: false))
    }

    func removeAll() {
        thumbnails.removeAllObjects()
        icons.removeAllObjects()
    }

    private func cachedIcon(_ key: String, load: () -> NSImage) -> NSImage {
        if let cached = icons.object(forKey: key as NSString) { return cached }
        let icon = load()
        icons.setObject(icon, forKey: key as NSString)
        return icon
    }

    private nonisolated static func decode(_ data: Data) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 320,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
