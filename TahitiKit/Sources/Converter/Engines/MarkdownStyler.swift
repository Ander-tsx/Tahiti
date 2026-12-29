import AppKit

/// Turns Markdown into formatted text: headings, emphasis, code, quotes, lists and links.
enum MarkdownStyler {
    private static let size: CGFloat = 12
    private static let headingSizes: [CGFloat] = [26, 21, 17, 15, 13, 12]

    static func rtf(from markdown: String) throws -> Data {
        let text = try styled(markdown)
        return try text.data(
            from: NSRange(location: 0, length: text.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
    }

    static func styled(_ markdown: String) throws -> NSAttributedString {
        let parsed = try AttributedString(markdown: markdown)
        let result = NSMutableAttributedString()
        var block: Int?
        for run in parsed.runs {
            let parts = run.presentationIntent?.components ?? []
            if let identity = parts.first?.identity, identity != block {
                if block != nil { result.append(NSAttributedString(string: "\n")) }
                block = identity
                result.append(NSAttributedString(string: marker(for: parts), attributes: attributes(run, parts)))
            }
            var text = String(parsed[run.range].characters)
            if parts.contains(where: \.isCode), text.hasSuffix("\n") { text.removeLast() }
            result.append(NSAttributedString(string: text, attributes: attributes(run, parts)))
        }
        return result
    }

    private static func marker(for parts: [PresentationIntent.IntentType]) -> String {
        guard let item = parts.lazy.compactMap(\.listOrdinal).first else { return "" }
        let list = parts.first { $0.kind == .orderedList || $0.kind == .unorderedList }
        return list?.kind == .orderedList ? "\(item).\t" : "•\t"
    }

    private static func attributes(
        _ run: AttributedString.Runs.Run, _ parts: [PresentationIntent.IntentType]
    ) -> [NSAttributedString.Key: Any] {
        let heading = parts.lazy.compactMap(\.headingLevel).first
        let inline = run.inlinePresentationIntent ?? []
        let isCode = inline.contains(.code) || parts.contains(where: \.isCode)
        let fontSize = heading.map { headingSizes[min(max($0, 1), headingSizes.count) - 1] } ?? size
        let isBold = heading != nil || inline.contains(.stronglyEmphasized)
        var font = isCode
            ? NSFont(name: "Menlo", size: fontSize - 1) ?? .monospacedSystemFont(ofSize: fontSize - 1, weight: .regular)
            : NSFont(name: "Helvetica", size: fontSize) ?? .systemFont(ofSize: fontSize)
        if isBold { font = NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask) }
        if inline.contains(.emphasized) { font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask) }

        let depth = parts.filter { $0.kind == .orderedList || $0.kind == .unorderedList }.count
        let isQuote = parts.contains { $0.kind == .blockQuote }
        let paragraph = NSMutableParagraphStyle()
        let indent = CGFloat(depth) * 20 + (isQuote ? 20 : 0)
        paragraph.headIndent = indent
        paragraph.firstLineHeadIndent = depth > 0 ? indent - 20 : indent
        paragraph.tabStops = [NSTextTab(textAlignment: .left, location: indent)]
        paragraph.paragraphSpacing = depth > 0 ? 3 : 8
        paragraph.paragraphSpacingBefore = heading == nil ? 0 : 8
        var attributes: [NSAttributedString.Key: Any] = [.font: font, .paragraphStyle: paragraph]
        if isQuote { attributes[.foregroundColor] = NSColor.darkGray }
        if let link = run.link { attributes[.link] = link }
        if inline.contains(.strikethrough) { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        return attributes
    }
}

private extension PresentationIntent.IntentType {
    var headingLevel: Int? { if case let .header(level) = kind { level } else { nil } }
    var listOrdinal: Int? { if case let .listItem(ordinal) = kind { ordinal } else { nil } }
    var isCode: Bool { if case .codeBlock = kind { true } else { false } }
}
