import PDFKit

struct PDFConverter {
    let job: ConversionJob

    func run() async throws -> [URL] {
        guard let document = PDFDocument(url: job.source), !document.isLocked, document.pageCount > 0 else {
            throw ConversionError.unreadable
        }
        return switch job.format {
        case .txt, .docx: try writeText(of: document)
        default: try drawPages(of: document)
        }
    }

    private func writeText(of document: PDFDocument) throws -> [URL] {
        guard let text = document.string,
              text.contains(where: { !$0.isWhitespace }) else { throw ConversionError.noText }
        let destination = job.destination()
        if job.format == .txt {
            try Data(text.utf8).write(to: destination)
        } else {
            let content = NSMutableAttributedString()
            for index in 0 ..< document.pageCount {
                guard let page = document.page(at: index)?.attributedString else { continue }
                if content.length > 0 { content.append(NSAttributedString(string: "\n")) }
                content.append(page)
            }
            let range = NSRange(location: 0, length: content.length)
            let data = try content.data(
                from: range,
                documentAttributes: [.documentType: NSAttributedString.DocumentType.officeOpenXML]
            )
            try data.write(to: destination)
        }
        return [destination]
    }

    private func drawPages(of document: PDFDocument) throws -> [URL] {
        let count = document.pageCount
        let digits = String(count).count
        return try (0 ..< count).map { index in
            try Task.checkCancellation()
            let number = String(index + 1)
            let padded = String(repeating: "0", count: digits - number.count) + number
            let destination = job.destination(suffix: count > 1 ? " \(padded)" : "")
            try autoreleasepool {
                guard let page = document.page(at: index) else { throw ConversionError.unreadable }
                try ImageConverter.write(draw(page), format: job.format, quality: job.quality, to: destination)
            }
            job.report(Double(index + 1) / Double(count))
            return destination
        }
    }

    private func draw(_ page: PDFPage) throws -> CGImage {
        let bounds = page.bounds(for: .cropBox)
        let isSideways = page.rotation % 180 != 0
        let scale = job.quality.pick(1.5, 2.0, 3.0)
        let size = CGSize(
            width: ((isSideways ? bounds.height : bounds.width) * scale).rounded(.up),
            height: ((isSideways ? bounds.width : bounds.height) * scale).rounded(.up)
        )
        return try ImageConverter.draw(size: size, alpha: .noneSkipLast) { context in
            context.setFillColor(.white)
            context.fill(CGRect(origin: .zero, size: size))
            context.scaleBy(x: scale, y: scale)
            page.draw(with: .cropBox, to: context)
        }
    }
}
