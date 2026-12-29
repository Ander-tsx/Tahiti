import AVFoundation
import ImageIO
import UniformTypeIdentifiers

struct VideoConverter {
    private static let longestGIF: TimeInterval = 60
    let job: ConversionJob

    func run() async throws -> [URL] {
        let asset = AVURLAsset(url: job.source)
        switch job.format {
        case .gif: return try await [writeGIF(from: asset)]
        case .m4a, .wav: return try await [extractSound(from: asset)]
        default:
            let destination = job.destination()
            try await export(asset, preset: preset, as: job.format == .mov ? .mov : .mp4, to: destination)
            return [destination]
        }
    }

    private var preset: String {
        if job.format == .hevc {
            return job.quality.pick(
                AVAssetExportPresetHEVC1920x1080, AVAssetExportPresetHEVC1920x1080,
                AVAssetExportPresetHEVCHighestQuality
            )
        }
        return job.quality.pick(
            AVAssetExportPreset1280x720, AVAssetExportPreset1920x1080, AVAssetExportPresetHighestQuality
        )
    }

    private func extractSound(from asset: AVURLAsset) async throws -> URL {
        guard try await !asset.loadTracks(withMediaType: .audio).isEmpty else { throw ConversionError.noSound }
        if job.format == .m4a {
            let destination = job.destination()
            try await export(asset, preset: AVAssetExportPresetAppleM4A, as: .m4a, to: destination)
            return destination
        }
        let sound = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).m4a")
        defer { try? FileManager.default.removeItem(at: sound) }
        try await export(asset, preset: AVAssetExportPresetAppleM4A, as: .m4a, to: sound)
        return try await AudioConverter(job: job).convert(sound)
    }

    private func export(_ asset: AVURLAsset, preset: String, as type: AVFileType, to destination: URL) async throws {
        guard let session = AVAssetExportSession(asset: asset, presetName: preset),
              session.supportedFileTypes.contains(type)
        else { throw ConversionError.unreadable }
        session.outputURL = destination
        session.outputFileType = type
        session.shouldOptimizeForNetworkUse = true
        let export = RunningExport(session: session)
        let progress = Task { [report = job.report] in
            while !Task.isCancelled {
                report(export.progress)
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
        defer { progress.cancel() }
        await withTaskCancellationHandler {
            await export.run()
        } onCancel: {
            export.cancel()
        }
        guard session.status == .completed else {
            try? FileManager.default.removeItem(at: destination)
            try Task.checkCancellation()
            throw session.error.map { ConversionError.tool($0.localizedDescription) } ?? .unreadable
        }
    }

    private func writeGIF(from asset: AVURLAsset) async throws -> URL {
        let length = try await asset.load(.duration).seconds
        guard try await !asset.loadTracks(withMediaType: .video).isEmpty,
              length > 0 else { throw ConversionError.unreadable }
        guard length <= Self.longestGIF else { throw ConversionError.tooLongForGIF }
        let rate = job.quality.pick(10.0, 12.0, 15.0)
        let side = job.quality.pick(320, 480, 720)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: side, height: side)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.5 / rate, preferredTimescale: 600)

        let count = max(Int(length * rate), 1)
        let destination = job.destination()
        guard let writer = CGImageDestinationCreateWithURL(
            destination as CFURL, UTType.gif.identifier as CFString, count, nil
        ) else { throw ConversionError.notWritable }
        let loop = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]]
        CGImageDestinationSetProperties(writer, loop as CFDictionary)
        let delay = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFUnclampedDelayTime: 1 / rate]]
        for index in 0 ..< count {
            try Task.checkCancellation()
            let frame = try await generator.image(at: CMTime(seconds: Double(index) / rate, preferredTimescale: 600))
                .image
            CGImageDestinationAddImage(writer, frame, delay as CFDictionary)
            job.report(Double(index + 1) / Double(count))
        }
        guard CGImageDestinationFinalize(writer) else { throw ConversionError.notWritable }
        return destination
    }
}

/// Reading the progress of an export session and cancelling it are safe from any thread.
private struct RunningExport: @unchecked Sendable {
    let session: AVAssetExportSession

    var progress: Double { Double(session.progress) }

    func run() async {
        await withCheckedContinuation { continuation in
            session.exportAsynchronously { continuation.resume() }
        }
    }

    func cancel() { session.cancelExport() }
}
