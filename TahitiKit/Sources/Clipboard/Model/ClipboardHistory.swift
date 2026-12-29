import Foundation

struct ClipboardLimits: Equatable {
    var maximumItems: Int
    var maximumAge: TimeInterval?
    var maximumBytes: Int
}

/// Newest first. Pinned items never expire and do not count towards the limits.
struct ClipboardHistory: Equatable {
    private(set) var items: [ClipboardItem] = []

    /// Adds an item, or moves the existing one with the same content to the front. Returns the stored item.
    @discardableResult
    mutating func insert(_ item: ClipboardItem) -> ClipboardItem {
        var item = item
        if let index = items.firstIndex(where: { $0.fingerprint == item.fingerprint }) {
            let existing = items.remove(at: index)
            item.id = existing.id
            item.isPinned = existing.isPinned
        }
        items.insert(item, at: 0)
        return item
    }

    mutating func promote(_ id: UUID, at date: Date) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items.remove(at: index)
        item.copiedAt = date
        items.insert(item, at: 0)
    }

    mutating func togglePin(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isPinned.toggle()
    }

    mutating func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
    }

    mutating func removeUnpinned() {
        items.removeAll { !$0.isPinned }
    }

    mutating func removeAll() {
        items = []
    }

    mutating func enforce(_ limits: ClipboardLimits, now: Date) {
        let oldest = limits.maximumAge.map { now.addingTimeInterval(-$0) } ?? .distantPast
        var count = 0
        var bytes = 0
        items.removeAll { item in
            guard !item.isPinned else { return false }
            guard item.copiedAt >= oldest, count < limits.maximumItems, bytes + item.byteCount <= limits.maximumBytes
            else { return true }
            count += 1
            bytes += item.byteCount
            return false
        }
    }
}
