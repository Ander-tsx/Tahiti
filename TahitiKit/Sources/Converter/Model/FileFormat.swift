import Foundation

/// Everything a file can become.
enum FileFormat: String, CaseIterable, Identifiable, Sendable {
    case jpeg, png, heic, webp, tiff, gif, bmp, ico, icns
    case pdf, docx, odt, rtf, html, txt
    case csv, tsv, json, plist
    case mp3, m4a, alac, wav, aiff, flac, ogg, opus
    case mp4, hevc, mov, webm, mkv

    var id: Self { self }

    var fileExtension: String {
        switch self {
        case .jpeg: "jpg"
        case .alac: "m4a"
        case .hevc: "mp4"
        default: rawValue
        }
    }

    var title: String {
        switch self {
        case .webp: "WebP"
        case .docx: "Word"
        case .txt: String(localized: "Text")
        case .m4a: "M4A"
        case .alac: "Apple Lossless"
        case .hevc: "MP4 (HEVC)"
        case .webm: "WebM"
        case .opus: "Opus"
        default: rawValue.uppercased()
        }
    }

    /// Whether a smaller file costs quality.
    var isLossy: Bool {
        switch self {
        case .jpeg, .heic, .webp, .gif, .mp3, .m4a, .ogg, .opus, .mp4, .hevc, .mov, .webm, .mkv: true
        default: false
        }
    }

    /// The encoder ffmpeg must have, for formats macOS cannot write.
    var encoder: String? {
        switch self {
        case .webp: "libwebp"
        case .mp3: "libmp3lame"
        case .ogg: "libvorbis"
        case .opus: "libopus"
        case .webm: "libvpx-vp9"
        case .mkv: "h264_videotoolbox"
        default: nil
        }
    }

    static func available(for kind: FileKind) -> [FileFormat] {
        switch kind {
        case .image: [.jpeg, .png, .heic, .webp, .pdf, .tiff, .gif, .bmp, .ico, .icns]
        case .pdf: [.jpeg, .png, .docx, .txt, .heic, .tiff]
        case .document: [.pdf, .docx, .odt, .rtf, .html, .txt]
        case .table: [.csv, .json, .tsv, .plist]
        case .audio: [.mp3, .m4a, .wav, .flac, .aiff, .alac, .ogg, .opus]
        case .video: [.mp4, .hevc, .mov, .gif, .mp3, .m4a, .wav, .webm, .mkv]
        }
    }

    /// Formats that fit every file, without the one they all have already.
    static func common(to files: [URL], ffmpeg: FFmpeg?) -> [FileFormat] {
        let kinds = Set(files.compactMap(FileKind.init))
        guard let first = kinds.first else { return [] }
        if ffmpeg == nil, files.contains(where: FileKind.needsFFmpeg) { return [] }
        let current = Set(files.map { $0.pathExtension.lowercased() })
        return available(for: first).filter { format in
            kinds.allSatisfy { available(for: $0).contains(format) }
                && format.encoder.map { ffmpeg?.encoders.contains($0) ?? false } ?? true
                && !(current == [format.fileExtension] && format != .hevc && format != .alac)
                && !(format == .jpeg && current == ["jpeg"])
        }
    }
}

enum Quality: String, Codable, CaseIterable, Sendable {
    case small, balanced, best

    func pick<Value>(_ small: Value, _ balanced: Value, _ best: Value) -> Value {
        switch self {
        case .small: small
        case .balanced: balanced
        case .best: best
        }
    }
}
