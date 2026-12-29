import Foundation

/// Uses the converter that ships with macOS.
struct AudioConverter {
    private static let tool = URL(filePath: "/usr/bin/afconvert")
    let job: ConversionJob

    func run() async throws -> [URL] {
        try await [convert(job.source)]
    }

    func convert(_ source: URL) async throws -> URL {
        let destination = job.destination()
        do {
            try await ToolRunner.check(Self.tool, options + [source.path, destination.path])
        } catch {
            try? FileManager.default.removeItem(at: destination)
            // The tool explains itself in four-letter codes.
            if case ConversionError.tool = error { throw ConversionError.unreadable }
            throw error
        }
        return destination
    }

    private var options: [String] {
        let isBest = job.quality == .best
        return switch job.format {
        case .m4a: ["-f", "m4af", "-d", "aac", "-b", job.quality.pick("96000", "160000", "256000"), "-q", "127"]
        case .alac: ["-f", "m4af", "-d", "alac"]
        case .aiff: ["-f", "AIFF", "-d", isBest ? "BEI24" : "BEI16"]
        case .flac: ["-f", "flac", "-d", "flac"]
        default: ["-f", "WAVE", "-d", isBest ? "LEI24" : "LEI16"]
        }
    }
}
