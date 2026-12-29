import AppKit
import SwiftUI
import TahitiUI

final class NoteTextView: NSTextView {
    var onFocusChange: (Bool) -> Void = { _ in }
    var fontSize = NotesSettings().fontSize {
        didSet { applyStyle() }
    }

    /// A text view built from its parts does not keep its storage alive.
    private var ownedStorage: NSTextStorage?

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

    private func setUp() {
        autoresizingMask = .width
        isVerticallyResizable = true
        maxSize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        textContainerInset = CGSize(width: 6, height: 9)
        drawsBackground = false
        isRichText = false
        allowsUndo = true
        insertionPointColor = NSColor(IslandPalette.accentTint)
        linkTextAttributes = [
            .foregroundColor: NSColor(IslandPalette.accentTint),
            .underlineStyle: NSUnderlineStyle.single.rawValue, .cursor: NSCursor.pointingHand,
        ]
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = true
        isContinuousSpellCheckingEnabled = false
        setAccessibilityLabel(String(localized: "Note"))
    }

    func show(_ text: String) {
        string = text
        if let textStorage { undoManager?.removeAllActions(withTarget: textStorage) }
        breakUndoCoalescing()
        applyStyle()
        scroll(.zero)
        setSelectedRange(NSRange(location: text.utf16.count, length: 0))
    }

    func focus() {
        // Outside the current SwiftUI update, which must not change state.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            window?.makeFirstResponder(self)
        }
    }

    // MARK: Typing

    override func insertNewline(_ sender: Any?) {
        guard perform(NoteList.newline(in: string as NSString, selection: selectedRange())) else {
            super.insertNewline(sender)
            return
        }
        perform(NoteList.renumbering(in: string as NSString, selection: selectedRange()))
    }

    override func insertText(_ text: Any, replacementRange: NSRange) {
        if text as? String == " ", !hasMarkedText(),
           perform(NoteList.space(in: string as NSString, selection: selectedRange())) { return }
        super.insertText(text, replacementRange: replacementRange)
    }

    override func insertTab(_ sender: Any?) {
        if !indent(by: 1) { super.insertTab(sender) }
    }

    override func insertBacktab(_: Any?) { indent(by: -1) }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let styles = ["b": NoteStyle.bold, "i": .italic]
        guard window?.firstResponder === self,
              event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command,
              let style = event.charactersIgnoringModifiers.flatMap({ styles[$0] })
        else { return super.performKeyEquivalent(with: event) }
        return perform(NoteList.toggle(style, in: string as NSString, selection: selectedRange()))
    }

    @discardableResult
    func perform(_ edit: NoteList.Edit?) -> Bool {
        guard let edit, shouldChangeText(in: edit.range, replacementString: edit.replacement) else { return false }
        textStorage?.replaceCharacters(in: edit.range, with: edit.replacement)
        didChangeText()
        setSelectedRange(edit.selection)
        return true
    }

    @discardableResult
    private func indent(by change: Int) -> Bool {
        perform(NoteList.indent(by: change, in: string as NSString, selection: selectedRange()))
    }

    // MARK: Checkboxes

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
        let styler = NoteStyler(fontSize: fontSize)
        styler.apply(to: textStorage)
        typingAttributes = styler.base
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
