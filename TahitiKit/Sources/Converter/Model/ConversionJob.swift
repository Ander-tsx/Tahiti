import Foundation

struct ConversionJob: Sendable {
    let source: URL
    let format: FileFormat
    let quality: Quality
    /// Where the results go. Must exist.
    let directory: URL
    let ffmpeg: FFmpeg?
    /// From 0 to 1. Only slow conversions report it.
    var report: @Sendable (Double) -> Void = { _ in }

    /// A free name next to earlier results, numbered when it is taken.
    func destination(suffix: String = "") -> URL {
        let name = source.deletingPathExtension().lastPathComponent + suffix
        return FreeName.url(for: URL(filePath: "/\(name).\(format.fileExtension)"), in: directory)
    }

    /// The files it created: usually one, or one per page for a PDF turned into images.
    func run() async throws -> [URL] {
        guard let kind = FileKind(source) else { throw ConversionError.unreadable }
        if format.encoder != nil || FileKind.needsFFmpeg(source) {
            return try await FFmpegConverter(job: self, kind: kind).run()
        }
        if format == .mp3 { return try await MP3Encoder(job: self).run() }
        return switch kind {
        case .image: try ImageConverter(job: self).run()
        case .pdf: try await PDFConverter(job: self).run()
        case .document: try await DocumentConverter(job: self).run()
        case .table: try TableConverter(job: self).run()
        case .audio: try await AudioConverter(job: self).run()
        case .video: try await VideoConverter(job: self).run()
        }
    }
}

enum ConversionError: LocalizedError, Equatable {
    case unreadable, notWritable, notATable, noText, noSound, tooLongForGIF
    case tool(String)

    var errorDescription: String? {
        switch self {
        case .unreadable: String(localized: "The file could not be read.")
        case .notWritable: String(localized: "The result could not be written.")
        case .notATable: String(localized: "Only lists of records can become a table.")
        case .noText: String(localized: "The PDF contains no text, only images.")
        case .noSound: String(localized: "The video has no sound.")
        case .tooLongForGIF: String(localized: "GIFs work for videos of up to one minute.")
        case let .tool(message): message
        }
    }
}
