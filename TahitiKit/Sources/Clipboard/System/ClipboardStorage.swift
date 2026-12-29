import Foundation

struct ClipboardLoadResult: Sendable {
    var items: [ClipboardItem] = []
    /// The index was damaged, so items were rebuilt from their contents.
    var wasRepaired = false
}

/// Keeps payloads in memory until a debounced write, or permanently when persistence is off.
/// All state is confined to `queue`, which also lets the app flush synchronously while quitting.
final class ClipboardStorage: @unchecked Sendable {
    private let directory: URL
    private let delay: TimeInterval
    private let queue = DispatchQueue(label: "Tahiti.ClipboardStorage", qos: .utility)
    private var onWriteResult: (@Sendable (Bool) -> Void)?
    private var isPersistent = false
    private var index: [ClipboardItem] = []
    private var payloads: [UUID: ClipboardPayload] = [:]
    private var pendingWrite: DispatchWorkItem?

    init(directory: URL, delay: TimeInterval = 1) {
        self.directory = directory
        self.delay = delay
    }

    /// `onWriteResult` reports whether each write succeeded, from a background queue.
    func load(
        isPersistent: Bool, onWriteResult: (@Sendable (Bool) -> Void)? = nil
    ) async -> ClipboardLoadResult {
        await perform { storage in
            storage.onWriteResult = onWriteResult
            storage.isPersistent = isPersistent
            storage.payloads = [:]
            storage.index = []
            guard isPersistent else {
                storage.erase()
                return ClipboardLoadResult()
            }
            let result = storage.readIndex()
            storage.index = result.items
            if result.wasRepaired { storage.scheduleWrite() }
            return result
        }
    }

    func payload(for id: UUID) async -> ClipboardPayload? {
        await perform { $0.payloads[id] ?? $0.readPayload(id) }
    }

    /// Replaces the index. Payloads whose item is gone are deleted.
    func update(_ items: [ClipboardItem], adding payload: ClipboardPayload? = nil, for id: UUID? = nil) {
        queue.async { [self] in
            index = items
            if let payload, let id { payloads[id] = payload }
            let ids = Set(items.map(\.id))
            payloads = payloads.filter { ids.contains($0.key) }
            scheduleWrite()
        }
    }

    func setPersistent(_ isPersistent: Bool) {
        queue.async { [self] in
            guard isPersistent != self.isPersistent else { return }
            self.isPersistent = isPersistent
            if isPersistent {
                scheduleWrite()
            } else {
                for item in index where payloads[item.id] == nil {
                    payloads[item.id] = readPayload(item.id)
                }
                erase()
            }
        }
    }

    /// Finishes pending writes and releases everything held in memory.
    func close() {
        queue.sync {
            if pendingWrite != nil { write() }
            onWriteResult = nil
            payloads = [:]
            index = []
        }
    }

    private func perform<Value: Sendable>(_ work: @escaping @Sendable (ClipboardStorage) -> Value) async -> Value {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: work(self)) }
        }
    }
}

private extension ClipboardStorage {
    static let payloadExtension = "clip"

    var indexURL: URL { directory.appending(path: "index.json") }

    func payloadURL(_ id: UUID) -> URL {
        directory.appending(path: "\(id.uuidString).\(Self.payloadExtension)")
    }

    func scheduleWrite() {
        pendingWrite?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.write() }
        pendingWrite = work
        queue.asyncAfter(deadline: .now() + delay, execute: work)
    }

    func write() {
        pendingWrite?.cancel()
        pendingWrite = nil
        guard isPersistent else { return }
        do {
            try prepareDirectory()
            for (id, payload) in payloads {
                try writePrivately(PropertyListEncoder.binary.encode(payload), to: payloadURL(id))
                payloads[id] = nil
            }
            try writePrivately(JSONEncoder().encode(index), to: indexURL)
            let ids = Set(index.map(\.id))
            for (id, url) in storedPayloads() where !ids.contains(id) {
                try FileManager.default.removeItem(at: url)
            }
            onWriteResult?(true)
        } catch {
            onWriteResult?(false)
        }
    }

    func prepareDirectory() throws {
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]
        )
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
        var url = directory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try url.setResourceValues(values)
    }

    func writePrivately(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    func erase() {
        pendingWrite?.cancel()
        pendingWrite = nil
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        do {
            try FileManager.default.removeItem(at: directory)
            onWriteResult?(true)
        } catch {
            onWriteResult?(false)
        }
    }

    func readIndex() -> ClipboardLoadResult {
        let stored = storedPayloads()
        guard FileManager.default.fileExists(atPath: indexURL.path) || !stored.isEmpty else {
            return ClipboardLoadResult()
        }
        let data = try? Data(contentsOf: indexURL)
        if let items = data.flatMap({ try? JSONDecoder().decode([ClipboardItem].self, from: $0) }) {
            return ClipboardLoadResult(items: items.filter { stored[$0.id] != nil })
        }
        let rebuilt = stored.compactMap { id, url -> ClipboardItem? in
            guard let payload = readPayload(id) else { return nil }
            let date = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            var item = ClipboardAnalyzer.item(for: payload, source: nil, date: date ?? .now)
            item?.id = id
            return item
        }
        return ClipboardLoadResult(items: rebuilt.sorted { $0.copiedAt > $1.copiedAt }, wasRepaired: true)
    }

    func readPayload(_ id: UUID) -> ClipboardPayload? {
        guard let data = try? Data(contentsOf: payloadURL(id)) else { return nil }
        return try? PropertyListDecoder().decode(ClipboardPayload.self, from: data)
    }

    func storedPayloads() -> [UUID: URL] {
        let urls = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        let pairs = (urls ?? []).filter { $0.pathExtension == Self.payloadExtension }.compactMap { url in
            UUID(uuidString: url.deletingPathExtension().lastPathComponent).map { ($0, url) }
        }
        return Dictionary(pairs) { first, _ in first }
    }
}

private extension PropertyListEncoder {
    static var binary: PropertyListEncoder {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return encoder
    }
}
