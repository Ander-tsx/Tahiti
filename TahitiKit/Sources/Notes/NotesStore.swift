import Foundation

/// Keeps the notes in one file, written a moment after the last keystroke.
@MainActor
final class NotesStore {
    private let url: URL
    private let saveDelay: Duration
    private var pending: [Note]?
    private var save: Task<Void, Never>?

    init(directory: URL, saveDelay: Duration) {
        url = directory.appending(path: "Notes.json")
        self.saveDelay = saveDelay
    }

    func load() -> [Note] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        if let notes = try? JSONDecoder().decode([Note].self, from: data) { return notes }
        // The next save would erase a file that cannot be read, so it is set aside.
        let copy = url.deletingPathExtension().appendingPathExtension("\(UUID().uuidString).json")
        try? FileManager.default.moveItem(at: url, to: copy)
        return []
    }

    func scheduleSave(_ notes: [Note]) {
        pending = notes
        save?.cancel()
        save = Task { [weak self, saveDelay] in
            try? await Task.sleep(for: saveDelay)
            if !Task.isCancelled { self?.flush() }
        }
    }

    func flush() {
        save?.cancel()
        guard let pending, let data = try? JSONEncoder().encode(pending) else { return }
        if (try? data.write(to: url, options: .atomic)) != nil { self.pending = nil }
    }
}
