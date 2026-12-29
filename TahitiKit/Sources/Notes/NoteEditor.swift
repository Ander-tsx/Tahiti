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

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NoteTextView else { return }
            onEdit(textView.string)
        }
    }
}

/// Lets buttons outside the editor act on its selection.
@MainActor
final class NoteEditorActions {
    fileprivate weak var textView: NoteTextView?

    func toggleChecklist() { textView?.toggleChecklist() }
}

final class NoteTextView: NSTextView {
    var onFocusChange: (Bool) -> Void = { _ in }
    var fontSize = NotesSettings().fontSize {
        didSet { applyStyle() }
    }

    convenience init(usingTextLayoutManager _: Bool) {
        let container = NSTextContainer(size: CGSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        let manager = NSLayoutManager()
        manager.addTextContainer(container)
        let storage = NSTextStorage()
        storage.addLayoutManager(manager)
        self.init(frame: .zero, textContainer: container)
        ownedStorage = storage
        setUp()
    }

    /// A text view built from its parts does not keep its storage alive.
    private var ownedStorage: NSTextStorage?

    private func setUp() {
        autoresizingMask = .width
        isVerticallyResizable = true
        maxSize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        textContainerInset = CGSize(width: 6, height: 9)
        drawsBackground = false
        isRichText = false
        allowsUndo = true
        insertionPointColor = NSColor(IslandPalette.accentTint)
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = true
        isContinuousSpellCheckingEnabled = false
        setAccessibilityLabel(String(localized: "Note"))
    }

    func show(_ text: String) {
        string = text
        undoManager?.removeAllActions(withTarget: textStorage as Any)
        breakUndoCoalescing()
        applyStyle()
        scroll(.zero)
        setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
    }

    func focus() {
        // Outside the current SwiftUI update, which must not change state.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            window?.makeFirstResponder(self)
        }
    }

    // MARK: Lists

    func toggleChecklist() {
        perform(NoteList.toggleChecklist(in: string as NSString, selection: selectedRange()))
        window?.makeFirstResponder(self)
    }

    override func insertNewline(_ sender: Any?) {
        if !perform(NoteList.newline(in: string as NSString, selection: selectedRange())) { super.insertNewline(sender)
        }
    }

    override func insertText(_ text: Any, replacementRange: NSRange) {
        if text as? String == " ", !hasMarkedText(),
           perform(NoteList.space(in: string as NSString, selection: selectedRange())) { return }
        super.insertText(text, replacementRange: replacementRange)
    }

    override func mouseDown(with event: NSEvent) {
        if let index = box(at: event), let edit = NoteList.toggle(at: index, in: string as NSString) {
            let selection = selectedRange()
            perform(edit)
            setSelectedRange(selection)
        } else {
            super.mouseDown(with: event)
        }
    }

    override func mouseMoved(with event: NSEvent) {
        if box(at: event) != nil { NSCursor.pointingHand.set() } else { super.mouseMoved(with: event) }
    }

    @discardableResult
    private func perform(_ edit: NoteList.Edit?) -> Bool {
        guard let edit, shouldChangeText(in: edit.range, replacementString: edit.replacement) else { return false }
        textStorage?.replaceCharacters(in: edit.range, with: edit.replacement)
        didChangeText()
        setSelectedRange(edit.selection)
        return true
    }

    /// The character of the checkbox under the pointer.
    private func box(at event: NSEvent) -> Int? {
        guard let layoutManager, let textContainer else { return nil }
        let origin = textContainerOrigin
        let point = convert(event.locationInWindow, from: nil)
        let place = CGPoint(x: point.x - origin.x, y: point.y - origin.y)
        let index = layoutManager.characterIndex(
            for: place, in: textContainer, fractionOfDistanceBetweenInsertionPoints: nil
        )
        guard NoteList.toggle(at: index, in: string as NSString) != nil else { return nil }
        let glyphs = layoutManager.glyphRange(
            forCharacterRange: NSRange(location: index, length: 1), actualCharacterRange: nil
        )
        let frame = layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer)
        return frame.insetBy(dx: -4, dy: -2).contains(place) ? index : nil
    }

    // MARK: Appearance

    override func didChangeText() {
        // Input methods style the text they are still composing.
        if !hasMarkedText() { applyStyle() }
        super.didChangeText()
    }

    func applyStyle() {
        guard let textStorage else { return }
        let text = string as NSString
        let body = NSFont.systemFont(ofSize: fontSize)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 2
        let base: [NSAttributedString.Key: Any] = [
            .font: body, .foregroundColor: NSColor.white, .paragraphStyle: paragraph,
        ]
        let list = NSMutableParagraphStyle()
        list.lineSpacing = 2
        list.headIndent = ("☐ " as NSString).size(withAttributes: [.font: body]).width
        textStorage.beginEditing()
        textStorage.setAttributes(base, range: NSRange(location: 0, length: text.length))
        var isTitlePending = true
        text
            .enumerateSubstrings(
                in: NSRange(location: 0, length: text.length),
                options: .byParagraphs
            ) { line, range, _, _ in
                guard let line, !line.allSatisfy(\.isWhitespace) else { return }
                if let marker = NoteList.marker(of: line) {
                    textStorage.addAttribute(.paragraphStyle, value: list, range: range)
                    textStorage.addAttribute(
                        .foregroundColor, value: NSColor(IslandPalette.accentTint),
                        range: NSRange(location: range.location, length: 1)
                    )
                    if marker == .done {
                        let rest = NSRange(location: range.location + 2, length: range.length - 2)
                        textStorage.addAttributes([
                            .foregroundColor: NSColor(IslandPalette.tertiary),
                            .strikethroughStyle: NSUnderlineStyle.single.rawValue,
                        ], range: rest)
                    }
                } else if isTitlePending {
                    let title = NSFont.systemFont(ofSize: self.fontSize + 2, weight: .semibold)
                    textStorage.addAttribute(.font, value: title, range: range)
                }
                isTitlePending = false
            }
        textStorage.endEditing()
        typingAttributes = base
    }

    // MARK: Focus

    override func becomeFirstResponder() -> Bool {
        let isAccepted = super.becomeFirstResponder()
        if isAccepted { onFocusChange(true) }
        return isAccepted
    }

    override func resignFirstResponder() -> Bool {
        let isAccepted = super.resignFirstResponder()
        if isAccepted { onFocusChange(false) }
        return isAccepted
    }
}
