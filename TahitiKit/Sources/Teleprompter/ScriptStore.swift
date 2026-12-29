import AppKit

/// Keeps the scripts in one file, written a moment after the last keystroke.
@MainActor
final class ScriptStore {
    private let url: URL
    private let saveDelay: Duration
    private var pending: [Script]?
    private var save: Task<Void, Never>?

    init(directory: URL, saveDelay: Duration = .milliseconds(600)) {
        url = directory.appending(path: "Teleprompter.json")
        self.saveDelay = saveDelay
    }

    func load() -> [Script] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Script].self, from: data)) ?? []
    }

    func scheduleSave(_ scripts: [Script]) {
        pending = scripts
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

enum ScriptFile {
    static let extensions = ["txt", "text", "md", "markdown", "rtf", "rtfd", "doc", "docx", "odt"]

    /// Reads plain and formatted documents, keeping only their words.
    static func text(of url: URL) throws -> String {
        let text: String
        if ["rtf", "rtfd", "doc", "docx", "odt"].contains(url.pathExtension.lowercased()) {
            text = try NSAttributedString(url: url, options: [:], documentAttributes: nil).string
        } else {
            var encoding = String.Encoding.utf8
            text = try (try? String(contentsOf: url, encoding: .utf8)) ?? String(
                contentsOf: url,
                usedEncoding: &encoding
            )
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
