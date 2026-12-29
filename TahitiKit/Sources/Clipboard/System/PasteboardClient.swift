import AppKit

enum PasteboardCapture: Equatable {
    case content(ClipboardPayload, source: String?)
    /// Nothing to store: private, ignored, unsupported or empty.
    case skipped
    /// The pasteboard has contents but none could be read.
    case unreadable
}

/// Reads and writes complete pasteboard contents.
@MainActor
struct PasteboardClient {
    static let maximumBytes = 64_000_000

    let pasteboard: NSPasteboard

    var changeCount: Int { pasteboard.changeCount }

    /// Privacy markers and ignored apps are checked before any data is requested.
    func capture(source: String?, settings: ClipboardSettings) -> PasteboardCapture {
        let initialCount = pasteboard.changeCount
        let items = pasteboard.pasteboardItems ?? []
        let types = Set(items.flatMap(\.types).map(\.rawValue)).union((pasteboard.types ?? []).map(\.rawValue))
        guard types.isDisjoint(with: ClipboardTypes.sensitive) else { return .skipped }

        let isRemote = types.contains(ClipboardTypes.remote)
        guard !isRemote || settings.includesOtherDevices else { return .skipped }
        let declared = types.contains(ClipboardTypes.source) ? pasteboard
            .string(forType: .init(ClipboardTypes.source)) : nil
        let sources = isRemote ? [] : [declared, source].compactMap(\.self)
        guard Set(sources).isDisjoint(with: settings.ignoredBundleIDs) else { return .skipped }

        var remaining = Self.maximumBytes
        var hasReadableTypes = false
        var entries: [[ClipboardPayload.Representation]] = []
        for item in items {
            let storable = Self.storableTypes(of: item)
            hasReadableTypes = hasReadableTypes || !storable.isEmpty
            var entry: [ClipboardPayload.Representation] = []
            for type in storable {
                guard let data = item.data(forType: type) else { continue }
                remaining -= data.count
                guard remaining >= 0 else { return .skipped }
                entry.append(.init(type: type.rawValue, data: data))
            }
            if !entry.isEmpty { entries.append(entry) }
        }
        // A copy that happened midway could mix two sources; the next check picks it up whole.
        guard pasteboard.changeCount == initialCount else { return .skipped }
        guard !entries.isEmpty else { return hasReadableTypes ? .unreadable : .skipped }
        return .content(ClipboardPayload(entries: entries), source: sources.first)
    }

    @discardableResult
    func write(_ payload: ClipboardPayload) -> Bool {
        pasteboard.clearContents()
        return pasteboard.writeObjects(payload.pasteboardItems())
    }

    private static func storableTypes(of item: NSPasteboardItem) -> [NSPasteboard.PasteboardType] {
        let names = Set(item.types.map(\.rawValue))
        return item.types.filter { type in
            // Finder attaches large icons to files, and TIFF copies are many times larger than their PNG.
            if type.rawValue == ClipboardTypes.icon, names.contains(ClipboardTypes.fileURL) { return false }
            if type == .tiff, names.contains("public.png") { return false }
            return ClipboardTypes.isStorable(type.rawValue)
        }
    }
}

@MainActor
extension ClipboardPayload {
    func pasteboardItems() -> [NSPasteboardItem] {
        entries.map { entry in
            let item = NSPasteboardItem()
            for representation in entry {
                item.setData(representation.data, forType: .init(representation.type))
            }
            return item
        }
    }
}
