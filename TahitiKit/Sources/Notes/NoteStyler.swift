import AppKit
import SwiftUI
import TahitiUI

/// Draws the marks of a note as what they mean, without changing its characters.
@MainActor
struct NoteStyler {
    private static let links = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    private static let accent = NSColor(IslandPalette.accentTint)
    private static let faint = NSColor(IslandPalette.tertiary)

    let fontSize: Double
    let base: [NSAttributedString.Key: Any]

    init(fontSize: Double) {
        self.fontSize = fontSize
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 2
        base = [
            .font: NSFont.systemFont(ofSize: fontSize), .foregroundColor: NSColor.white, .paragraphStyle: paragraph,
        ]
    }

    func apply(to storage: NSTextStorage) {
        let text = storage.string
        let all = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.setAttributes(base, range: all)
        styleLines(of: storage, in: all)
        for style in NoteStyle.all { emphasize(style, in: storage) }
        for tag in NoteTag.ranges(in: text) {
            storage.addAttributes([.foregroundColor: Self.accent], range: tag)
        }
        for match in Self.links?.matches(in: text, range: all) ?? [] {
            if let url = match.url { storage.addAttribute(.link, value: url, range: match.range) }
        }
        storage.endEditing()
    }

    private func styleLines(of storage: NSTextStorage, in all: NSRange) {
        var isTitlePending = true
        (storage.string as NSString).enumerateSubstrings(in: all, options: .byParagraphs) { text, range, _, _ in
            guard let text, !text.allSatisfy(\.isWhitespace) else { return }
            let line = NoteLine(text)
            if line.marker != nil {
                styleItem(line, in: storage, range: range)
            } else if let level = line.headingLevel {
                let size = fontSize + [5, 3, 1][level - 1]
                storage.addAttribute(.font, value: NSFont.systemFont(ofSize: size, weight: .bold), range: range)
                let mark = NSRange(location: range.location, length: level)
                storage.addAttribute(.foregroundColor, value: Self.faint, range: mark)
            } else if isTitlePending {
                let title = NSFont.systemFont(ofSize: fontSize + 2, weight: .semibold)
                storage.addAttribute(.font, value: title, range: range)
            }
            isTitlePending = false
        }
    }

    private func styleItem(_ line: NoteLine, in storage: NSTextStorage, range: NSRange) {
        guard let marker = line.marker else { return }
        let font = NSFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .regular)
        let step = fontSize * 1.5
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 2
        paragraph.defaultTabInterval = step
        paragraph.tabStops = []
        paragraph.headIndent = step * Double(line.indent) + (marker.text as NSString)
            .size(withAttributes: [.font: font]).width
        storage.addAttributes([.paragraphStyle: paragraph, .font: font], range: range)
        let prefix = line.prefix.utf16.count
        let mark = NSRange(location: range.location, length: prefix)
        storage.addAttribute(.foregroundColor, value: Self.accent, range: mark)
        if marker == .done {
            let rest = NSRange(location: range.location + prefix, length: range.length - prefix)
            storage.addAttributes([
                .foregroundColor: Self.faint, .strikethroughStyle: NSUnderlineStyle.single.rawValue,
            ], range: rest)
        }
    }

    private func emphasize(_ style: NoteStyle, in storage: NSTextStorage) {
        let length = style.delimiter.utf16.count
        for match in style.matches(in: storage.string) {
            let inner = match.range(at: 1)
            switch style.delimiter {
            case NoteStyle.bold.delimiter: addTrait(.boldFontMask, to: inner, in: storage)
            case NoteStyle.italic.delimiter: addTrait(.italicFontMask, to: inner, in: storage)
            case NoteStyle.strikethrough.delimiter:
                storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: inner)
            default:
                storage.addAttributes([
                    .font: NSFont.monospacedSystemFont(ofSize: fontSize - 0.5, weight: .regular),
                    .backgroundColor: NSColor(IslandPalette.fill),
                ], range: inner)
            }
            for start in [match.range.location, NSMaxRange(match.range) - length] {
                let mark = NSRange(location: start, length: length)
                storage.addAttribute(.foregroundColor, value: Self.faint, range: mark)
            }
        }
    }

    private func addTrait(_ trait: NSFontTraitMask, to range: NSRange, in storage: NSTextStorage) {
        storage.enumerateAttribute(.font, in: range) { value, part, _ in
            guard let font = value as? NSFont else { return }
            storage.addAttribute(.font, value: NSFontManager.shared.convert(font, toHaveTrait: trait), range: part)
        }
    }
}
