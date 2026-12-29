import AppKit
import SwiftUI
import TahitiUI

struct NoteEditor: NSViewRepresentable {
    let noteID: Note.ID
    let text: String
    let fontSize: Double
    let focusRequest: Int
    let actions: NoteEditorActions
    let onEdit: (String) -> Void
    let onOpenLink: (URL) -> Void
    let onFocusChange: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        let textView = NoteTextView(usingTextLayoutManager: false)
        textView.delegate = context.coordinator
        scrollView.documentView = textView
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.scrollerStyle = .overlay
        actions.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NoteTextView else { return }
        let coordinator = context.coordinator
        coordinator.onEdit = onEdit
        coordinator.onOpenLink = onOpenLink
        textView.onFocusChange = onFocusChange
        if coordinator.noteID != noteID || textView.string != text {
            coordinator.noteID = noteID
            textView.show(text)
        }
        if textView.fontSize != fontSize { textView.fontSize = fontSize }
        if coordinator.focusRequest != focusRequest {
            // A new editor only takes the keyboard for a new note, not because its tab was opened.
            if coordinator.focusRequest != nil || text.isEmpty { textView.focus() }
            coordinator.focusRequest = focusRequest
        }
    }

    static func dismantleNSView(_ scrollView: NSScrollView, coordinator _: Coordinator) {
        (scrollView.documentView as? NoteTextView)?.onFocusChange(false)
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var noteID: Note.ID?
        var focusRequest: Int?
        var onEdit: (String) -> Void = { _ in }
        var onOpenLink: (URL) -> Void = { _ in }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NoteTextView else { return }
            onEdit(textView.string)
        }

        func textView(_: NSTextView, clickedOnLink link: Any, at _: Int) -> Bool {
            guard let url = link as? URL else { return false }
            onOpenLink(url)
            return true
        }
    }
}

/// Lets the buttons outside the editor act on its selection.
@MainActor
final class NoteEditorActions {
    weak var textView: NoteTextView?

    func toggleList(_ kind: NoteList.Kind) {
        change { NoteList.toggleList(kind, in: $0, selection: $1) }
    }

    func toggleHeading() {
        change { NoteList.toggleHeading(in: $0, selection: $1) }
    }

    func toggle(_ style: NoteStyle) {
        change { NoteList.toggle(style, in: $0, selection: $1) }
    }

    private func change(_ edit: (NSString, NSRange) -> NoteList.Edit) {
        guard let textView else { return }
        textView.perform(edit(textView.string as NSString, textView.selectedRange()))
        textView.window?.makeFirstResponder(textView)
    }
}
