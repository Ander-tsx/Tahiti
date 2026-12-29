import AppKit
@testable import Notes
import SwiftUI
import TahitiCore
import TahitiTestSupport
import TahitiUI
import XCTest

final class NoteListTests: XCTestCase {
    private func apply(_ edit: NoteList.Edit?, to text: String) -> String? {
        edit.map { (text as NSString).replacingCharacters(in: $0.range, with: $0.replacement) }
    }

    private func caret(_ location: Int) -> NSRange { NSRange(location: location, length: 0) }

    func testShorthandsStartLists() {
        XCTAssertEqual(apply(NoteList.space(in: "-", selection: caret(1)), to: "-"), "• ")
        XCTAssertEqual(apply(NoteList.space(in: "a\n[]", selection: caret(4)), to: "a\n[]"), "a\n☐ ")
        XCTAssertEqual(apply(NoteList.space(in: "[X]", selection: caret(3)), to: "[X]"), "☑ ")
        XCTAssertNil(NoteList.space(in: "a -", selection: caret(3)))
    }

    func testReturnContinuesAndEndsLists() {
        let list = "☑ milk"
        let edit = NoteList.newline(in: list as NSString, selection: caret(6))
        XCTAssertEqual(apply(edit, to: list), "☑ milk\n☐ ")
        XCTAssertEqual(edit?.selection.location, 9)
        XCTAssertEqual(apply(NoteList.newline(in: "a\n☐ ", selection: caret(4)), to: "a\n☐ "), "a\n")
        XCTAssertNil(NoteList.newline(in: "plain", selection: caret(5)))
        XCTAssertNil(NoteList.newline(in: "☐ a", selection: caret(0)))
    }

    func testCheckingAnItem() {
        let text = "Shop\n☐ milk"
        XCTAssertEqual(apply(NoteList.toggle(at: 5, in: text as NSString), to: text), "Shop\n☑ milk")
        XCTAssertNil(NoteList.toggle(at: 7, in: text as NSString))
        XCTAssertNil(NoteList.toggle(at: 0, in: "• a"))
        XCTAssertNil(NoteList.toggle(at: 0, in: ""))
    }

    func testMakingAChecklistAndBack() {
        let text = "a\n• b\nc\n"
        let all = NSRange(location: 0, length: 7)
        let list = apply(NoteList.toggleChecklist(in: text as NSString, selection: all), to: text)
        XCTAssertEqual(list, "☐ a\n☐ b\n☐ c\n")
        let back = NoteList.toggleChecklist(in: "☐ a\n☑ b", selection: NSRange(location: 0, length: 6))
        XCTAssertEqual(apply(back, to: "☐ a\n☑ b"), "a\nb")
        XCTAssertEqual(apply(NoteList.toggleChecklist(in: "", selection: caret(0)), to: ""), "☐ ")
    }

    func testFacts() {
        let note = Note(text: "\n☐ Milk \n☑ Bread")
        XCTAssertEqual(note.title, "Milk")
        XCTAssertEqual(note.preview, "Bread")
        XCTAssertEqual(note.progress?.done, 1)
        XCTAssertEqual(note.progress?.total, 2)
        XCTAssertNil(Note(text: "• a").progress)
    }
}

@MainActor
final class NotesControllerTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "Notes-\(UUID().uuidString)")
    private lazy var context = ModuleContext(
        preferences: PreferencesStore(defaults: MemoryDefaults()), notices: NoticeCenter(), hotKeys: HotKeyCenter(),
        island: IslandState(), storageDirectory: folder
    )

    override func setUp() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func makeController(undoTime: Duration = .seconds(8)) -> NotesController {
        let controller = NotesController(context: context, saveDelay: .milliseconds(5), undoTime: undoTime)
        controller.activate()
        return controller
    }

    func testNotesSurviveARestartAndEmptyOnesDoNot() {
        let controller = makeController()
        controller.addNote("First")
        controller.addNote()
        controller.edit("Second")
        controller.addNote()
        controller.deactivate()
        let restored = makeController()
        XCTAssertEqual(restored.visibleNotes.map(\.text), ["Second", "First"])
        XCTAssertEqual(restored.selected?.text, "Second")
    }

    func testPinsAndSearch() throws {
        let controller = makeController()
        controller.addNote("Café list")
        controller.addNote("Other")
        try controller.togglePin(XCTUnwrap(controller.notes.first).id)
        XCTAssertEqual(controller.visibleNotes.first?.text, "Café list")
        controller.query = "cafe li"
        XCTAssertEqual(controller.visibleNotes.count, 1)
        controller.addNote()
        XCTAssertEqual(controller.query, "")
    }

    func testDeletingCanBeUndoneForAWhile() async throws {
        let controller = makeController(undoTime: .milliseconds(40))
        controller.addNote("Keep")
        controller.addNote("Gone")
        try controller.delete(XCTUnwrap(controller.selectedID))
        XCTAssertEqual(controller.selected?.text, "Keep")
        controller.restoreDeleted()
        XCTAssertEqual(controller.selected?.text, "Gone")
        try controller.delete(XCTUnwrap(controller.selectedID))
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertNil(controller.deleted)
    }

    func testAnUnreadableFileIsSetAside() throws {
        try Data("broken".utf8).write(to: folder.appending(path: "Notes.json"))
        let controller = makeController()
        controller.addNote("New")
        controller.deactivate()
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).count, 2)
    }

    func testTheEditorTypesLists() {
        let view = NoteTextView(usingTextLayoutManager: false)
        view.frame = CGRect(x: 0, y: 0, width: 300, height: 150)
        view.show("")
        for key in ["Shop", "\n", "[]", " ", "milk", "\n", "eggs"] {
            if key == "\n" { view.insertNewline(nil) } else { view.insertText(
                key,
                replacementRange: view.selectedRange()
            ) }
        }
        XCTAssertEqual(view.string, "Shop\n☐ milk\n☐ eggs")
        let title = view.textStorage?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
        XCTAssertEqual(title?.pointSize, 15)
    }

    func testEditingHoldsTheIslandOpen() {
        let controller = makeController()
        controller.setEditing(true)
        XCTAssertTrue(context.island.isPinned)
        controller.leaveEditor()
        XCTAssertFalse(context.island.isPinned)
    }

    func testSnapshots() throws {
        let controller = makeController()
        func render(_ name: String) throws {
            try snapshot(NotesView(controller: controller), size: IslandMetrics.contentSize, name: "notes-\(name)")
        }
        try render("empty")
        controller.addNote("Reading\nThe Moon and Sixpence")
        controller.addNote("Ideas for the site\nA film inside the island")
        controller.addNote(
            "Trip to Tahiti\n☑ Book the flight\n☑ Renew the passport\n☐ Find a place near the lagoon\n☐ Snorkel\n"
                + "• Ask Lucía about the ferry"
        )
        try controller.togglePin(XCTUnwrap(controller.selectedID))
        try render("page")
        try snapshot(
            NotesSettingsView(controller: controller), size: CGSize(width: 520, height: 260), name: "notes-settings",
            background: Color(white: 0.15)
        )
    }
}
