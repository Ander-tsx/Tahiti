import AppKit

/// Relies on the text converter of macOS, which never loads anything a document links to.
struct DocumentConverter {
    private static let tool = URL(filePath: "/usr/bin/textutil")
    private static let plainText: Set = ["txt", "text"]
    private static let markdown: Set = ["md", "markdown"]
    let job: ConversionJob

    func run() async throws -> [URL] {
        let destination = job.destination()
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        var source = job.source
        if Self.markdown.contains(source.pathExtension.lowercased()), job.format != .txt {
            source = folder.appending(path: "styled.rtf")
            try MarkdownStyler.rtf(from: String(contentsOf: job.source, encoding: .utf8)).write(to: source)
        }
        if job.format == .pdf {
            let rich = folder.appending(path: "rich.rtfd", directoryHint: .isDirectory)
            try await convert(source, to: "rtfd", at: rich)
            let text = try NSAttributedString(url: rich, options: [:], documentAttributes: nil)
            try TextPaginator(text: text).write(to: destination)
        } else {
            try await convert(source, to: job.format.rawValue, at: destination)
        }
        return [destination]
    }

    private func convert(_ source: URL, to format: String, at destination: URL) async throws {
        var arguments = ["-convert", format, "-noload", "-output", destination.path]
        let name = source.pathExtension.lowercased()
        if Self.plainText.union(Self.markdown).contains(name) {
            arguments += ["-format", "txt", "-font", "Helvetica", "-fontsize", "12"]
        }
        // Without this hint, accents in files that don't name their encoding come out garbled.
        let isText = Self.plainText.union(Self.markdown).union(["html", "htm"]).contains(name)
        if isText, (try? String(contentsOf: source, encoding: .utf8)) != nil {
            arguments += ["-inputencoding", "UTF-8"]
        }
        try await ToolRunner.check(Self.tool, arguments + ["--", source.path])
        // The tool reports success even when it could not read the file.
        guard FileManager.default.fileExists(atPath: destination.path) else { throw ConversionError.unreadable }
    }
}

/// Lays text out on pages and draws them into a PDF.
struct TextPaginator {
    /// US Letter or A4, following the region of the Mac.
    static var page: CGSize {
        Locale.current.measurementSystem == .us ? CGSize(width: 612, height: 792) : CGSize(width: 595, height: 842)
    }

    private static let margin: CGFloat = 64
    let text: NSAttributedString

    func write(to url: URL) throws {
        let page = Self.page
        let area = CGRect(origin: .zero, size: page).insetBy(dx: Self.margin, dy: Self.margin)
        let storage = NSTextStorage(attributedString: text)
        let manager = NSLayoutManager()
        storage.addLayoutManager(manager)
        var box = CGRect(origin: .zero, size: page)
        guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { throw ConversionError.notWritable }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }

        var laidOut = 0
        repeat {
            try Task.checkCancellation()
            let container = NSTextContainer(size: area.size)
            container.lineFragmentPadding = 0
            manager.addTextContainer(container)
            let glyphs = manager.glyphRange(for: container)
            // Something larger than a page would otherwise never fit.
            guard glyphs.length > 0 || laidOut == 0 else { break }
            context.beginPDFPage(nil)
            context.translateBy(x: 0, y: page.height)
            context.scaleBy(x: 1, y: -1)
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
            manager.drawBackground(forGlyphRange: glyphs, at: area.origin)
            manager.drawGlyphs(forGlyphRange: glyphs, at: area.origin)
            context.endPDFPage()
            laidOut = NSMaxRange(glyphs)
        } while laidOut < manager.numberOfGlyphs
        context.closePDF()
    }
}
