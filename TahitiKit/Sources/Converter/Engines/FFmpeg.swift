import Foundation

/// The user's own copy of ffmpeg, which adds the formats macOS cannot write.
struct FFmpeg: Equatable, Sendable {
    let url: URL
    let encoders: Set<String>

    private static let folders = [
        "/opt/homebrew/bin",
        "/usr/local/bin",
        "/opt/local/bin",
        "\(NSHomeDirectory())/.local/bin",
    ]

    static func find() async -> FFmpeg? {
        for folder in folders {
            let url = URL(filePath: folder).appending(path: "ffmpeg")
            guard FileManager.default.isExecutableFile(atPath: url.path),
                  let output = try? await ToolRunner.run(url, ["-hide_banner", "-encoders"]), output.status == 0
            else { continue }
            return FFmpeg(url: url, encoders: encoders(in: output.text))
        }
        return nil
    }

    /// Rows look like ` A....D libmp3lame  libmp3lame MP3`.
    static func encoders(in list: String) -> Set<String> {
        Set(list.split(whereSeparator: \.isNewline).compactMap { row in
            let words = row.split(separator: " ", maxSplits: 2)
            return words.count > 1 && words[0].count == 6 ? String(words[1]) : nil
        })
    }
}

struct FFmpegConverter {
    let job: ConversionJob
    let kind: FileKind

    func run() async throws -> [URL] {
        guard let ffmpeg = job.ffmpeg else { throw ConversionError.unreadable }
        let destination = job.destination()
        let input = kind == .image ? try temporaryPNG() : job.source
        defer { if input != job.source { try? FileManager.default.removeItem(at: input) } }
        let length = DurationReader()
        let arguments = [
            "-hide_banner",
            "-loglevel",
            "error",
            "-nostdin",
            "-y",
            "-progress",
            "pipe:1",
            "-i",
            input.path,
        ]
        let info = try await ToolRunner.run(ffmpeg.url, ["-hide_banner", "-nostdin", "-i", input.path])
        let total = length.seconds(in: info.errors)
        do {
            try await ToolRunner.check(ffmpeg.url, arguments + options + [destination.path]) { [job] line in
                guard let total, let done = length.progress(in: line) else { return }
                job.report(min(done / total, 1))
            }
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
        return [destination]
    }

    /// ffmpeg reads few image formats, but macOS reads nearly all of them.
    private func temporaryPNG() throws -> URL {
        let folder = FileManager.default.temporaryDirectory
        let copy = ConversionJob(source: job.source, format: .png, quality: .best, directory: folder, ffmpeg: nil)
        let url = folder.appending(path: "\(UUID().uuidString).png")
        try ImageConverter(job: copy).write(to: url)
        return url
    }

    private var options: [String] {
        let quality = job.quality
        let h264 = ["-c:v", "h264_videotoolbox", "-q:v", quality.pick("45", "60", "75"), "-pix_fmt", "yuv420p"]
        let aac = ["-c:a", "aac", "-b:a", quality.pick("96k", "160k", "256k")]
        let soundOnly = ["-vn", "-map", "0:a:0", "-map_metadata", "0"]
        let video = ["-map", "0:v:0", "-map", "0:a:0?"]
        return switch job.format {
        case .webp: ["-c:v", "libwebp", "-quality", quality.pick("60", "80", "95")]
        case .mp3: soundOnly + ["-c:a", "libmp3lame", "-q:a", quality.pick("6", "3", "0")]
        case .ogg: soundOnly + ["-c:a", "libvorbis", "-q:a", quality.pick("3", "5", "8")]
        case .opus: soundOnly + ["-c:a", "libopus", "-b:a", quality.pick("64k", "112k", "192k")]
        case .m4a: soundOnly + aac
        case .alac: soundOnly + ["-c:a", "alac"]
        case .wav, .aiff, .flac: soundOnly
        case .webm:
            video + [
                "-c:v",
                "libvpx-vp9",
                "-crf",
                quality.pick("40", "33", "26"),
                "-b:v",
                "0",
                "-row-mt",
                "1",
                "-deadline",
                "good",
                "-cpu-used",
                "4",
                "-c:a",
                "libopus",
            ]
        case .hevc:
            video + ["-c:v", "hevc_videotoolbox", "-q:v", quality.pick("45", "60", "75"), "-tag:v", "hvc1"] + aac
        case .gif: ["-t", "60", "-vf", "fps=12,scale='min(iw,\(quality.pick(320, 480, 720)))':-2"]
        default: video + h264 + aac
        }
    }
}

private struct DurationReader: Sendable {
    /// From the line `Duration: 00:01:02.50, start: …`.
    func seconds(in text: String) -> Double? {
        guard let match = text.firstMatch(of: /Duration: (\d+):(\d+):(\d+(?:\.\d+)?)/),
              let hours = Double(match.1), let minutes = Double(match.2), let seconds = Double(match.3)
        else { return nil }
        let total = hours * 3600 + minutes * 60 + seconds
        return total > 0 ? total : nil
    }

    func progress(in line: String) -> Double? {
        line.wholeMatch(of: /out_time_us=(\d+)/).flatMap { Double($0.1) }.map { $0 / 1_000_000 }
    }
}
