import AppKit
import Observation
import TahitiUI

@MainActor
@Observable
final class NotesController {
    static let moduleID = "notes"
    private static let settingsKey = "notes.settings"
    private static let shortcutKey = "notes.shortcut"
    private static let shortcutID = "notes.new"
    private static let pinID = "notes.editor"

    private(set) var notes: [Note] = []
    private(set) var selectedID: Note.ID?
    /// The last deleted note, until it is restored or its time runs out.
    private(set) var deleted: Note?
    /// Grows when the editor should take the keyboard.
    private(set) var focusRequest = 0
    private(set) var isShortcutAvailable = true
    var query = ""

    var settings: NotesSettings {
        didSet { if settings != oldValue { context.preferences.save(settings, for: Self.settingsKey) } }
    }

    /// Opens the island on a new note from any app.
    var shortcut: KeyCombo? {
        didSet {
            guard shortcut != oldValue else { return }
            context.preferences.save(shortcut, for: Self.shortcutKey)
            registerShortcut()
        }
    }

    @ObservationIgnored private let context: ModuleContext
    @ObservationIgnored private let store: NotesStore
    @ObservationIgnored private let undoTime: Duration
    @ObservationIgnored private var forgetting: Task<Void, Never>?
    @ObservationIgnored private var isActive = false

    init(context: ModuleContext, saveDelay: Duration = .milliseconds(500), undoTime: Duration = .seconds(8)) {
        self.context = context
        self.undoTime = undoTime
        store = NotesStore(directory: context.storageDirectory, saveDelay: saveDelay)
        settings = context.preferences.load(for: Self.settingsKey) ?? NotesSettings()
        shortcut = context.preferences.load(KeyCombo?.self, for: Self.shortcutKey) ?? nil
    }

    var selected: Note? { notes.first { $0.id == selectedID } }

    /// Pinned notes first, then the most recent.
    var visibleNotes: [Note] {
        let words = query.split(separator: " ")
        return notes
            .filter { note in words.allSatisfy { note.text.localizedStandardContains($0) } }
            .sorted { $0.isPinned != $1.isPinned ? $0.isPinned : $0.modified > $1.modified }
    }

    func activate() {
        isActive = true
        notes = store.load()
        selectedID = visibleNotes.first?.id
        registerShortcut()
    }

    func deactivate() {
        isActive = false
        leaveEditor()
        context.hotKeys.unregister(id: Self.shortcutID)
    }

    // MARK: Editing

    func addNote(_ text: String = "") {
        discardEmptyNote()
        query = ""
        let note = Note(text: text)
        notes.append(note)
        selectedID = note.id
        focusRequest += 1
        if !note.isEmpty { save() }
    }

    func select(_ id: Note.ID) {
        guard id != selectedID else { return }
        discardEmptyNote()
        selectedID = id
    }

    func edit(_ text: String) {
        guard let index = notes.firstIndex(where: { $0.id == selectedID }), notes[index].text != text else { return }
        notes[index].text = text
        notes[index].modified = Date()
        save()
    }

    func togglePin(_ id: Note.ID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].isPinned.toggle()
        save()
    }

    func copy(_ note: Note) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(note.text, forType: .string)
        context.notices.post(Notice(symbolName: "doc.on.doc.fill", title: String(localized: "Copied")))
    }

    func delete(_ id: Note.ID) {
        let order = visibleNotes
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        let note = notes.remove(at: index)
        if selectedID == id {
            let place = order.firstIndex { $0.id == id } ?? 0
            let rest = order.filter { $0.id != id }
            selectedID = rest.isEmpty ? visibleNotes.first?.id : rest[min(place, rest.count - 1)].id
        }
        save()
        guard !note.isEmpty else { return }
        deleted = note
        forgetting?.cancel()
        forgetting = Task { [weak self, undoTime] in
            try? await Task.sleep(for: undoTime)
            if !Task.isCancelled { self?.deleted = nil }
        }
    }

    func restoreDeleted() {
        guard let note = deleted else { return }
        forgetting?.cancel()
        deleted = nil
        discardEmptyNote()
        query = ""
        notes.append(note)
        selectedID = note.id
        save()
    }

    /// The island stays open while the user writes, wherever the pointer goes.
    func setEditing(_ isEditing: Bool) {
        context.island.setPinned(isEditing, by: Self.pinID)
    }

    func leaveEditor() {
        setEditing(false)
        discardEmptyNote()
        store.flush()
    }

    private func discardEmptyNote() {
        guard let note = selected, note.isEmpty else { return }
        notes.removeAll { $0.id == note.id }
        selectedID = visibleNotes.first?.id
        save()
    }

    private func save() { store.scheduleSave(notes.filter { !$0.isEmpty }) }

    // MARK: Shortcut

    private func registerShortcut() {
        guard isActive, let shortcut else {
            context.hotKeys.unregister(id: Self.shortcutID)
            isShortcutAvailable = true
            return
        }
        isShortcutAvailable = context.hotKeys.register(shortcut, id: Self.shortcutID) { [weak self] in
            self?.context.island.expand(moduleID: Self.moduleID)
            self?.addNote()
        }
    }
}
