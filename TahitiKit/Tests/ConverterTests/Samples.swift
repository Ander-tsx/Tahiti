import AppKit
import AVFoundation
@testable import Converter
import TahitiCore
import TahitiTestSupport
import TahitiUI
import XCTest

/// Makes real files in a folder that disappears after the test.
final class Samples {
    let folder: URL
    let results: URL

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "ConverterTests-\(UUID().uuidString)")
        results = folder.appending(path: "Results")
        try FileManager.default.createDirectory(at: results, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    func write(_ text: String, _ name: String) throws -> URL {
        let url = folder.appending(path: name)
        try Data(text.utf8).write(to: url)
        return url
    }

    func image(_ name: String = "Beach.png", width: Int = 120, height: Int = 80) throws -> URL {
        let image = try ImageConverter.draw(size: CGSize(width: width, height: height)) { context in
            context.setFillColor(red: 1, green: 0.4, blue: 0.2, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
        }
        let url = folder.appending(path: name)
        let format = try XCTUnwrap(FileFormat.allCases.first { $0.fileExtension == url.pathExtension })
        try ImageConverter.write(image, format: format, quality: .best, to: url)
        return url
    }

    func sound(_ name: String = "Waves.wav", rate: Double = 44100, seconds: Double = 0.5) throws -> URL {
        let url = folder.appending(path: name)
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2))
        let count = AVAudioFrameCount(rate * seconds)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count))
        buffer.frameLength = count
        for channel in 0 ..< 2 {
            for frame in 0 ..< Int(count) {
                buffer.floatChannelData?[channel][frame] = Float(sin(Double(frame) * 440 * 2 * .pi / rate) * 0.4)
            }
        }
        try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)
        return url
    }

    /// A silent half-second clip.
    func video(_ name: String = "Tide.mov") async throws -> URL {
        let url = folder.appending(path: name)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 320, AVVideoHeightKey: 180,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        for frame in 0 ..< 12 {
            var buffer: CVPixelBuffer?
            CVPixelBufferCreate(nil, 320, 180, kCVPixelFormatType_32BGRA, nil, &buffer)
            let pixels = try XCTUnwrap(buffer)
            CVPixelBufferLockBaseAddress(pixels, [])
            let size = CVPixelBufferGetBytesPerRow(pixels) * 180
            memset(CVPixelBufferGetBaseAddress(pixels), Int32(frame * 20), size)
            CVPixelBufferUnlockBaseAddress(pixels, [])
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            adaptor.append(pixels, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 24))
        }
        input.markAsFinished()
        await writer.finishWriting()
        XCTAssertEqual(writer.status, .completed)
        return url
    }

    func convert(
        _ source: URL, to format: FileFormat, quality: Quality = .balanced, ffmpeg: FFmpeg? = nil
    ) async throws -> [URL] {
        try await ConversionJob(source: source, format: format, quality: quality, directory: results, ffmpeg: ffmpeg)
            .run()
    }

    func convertOne(_ source: URL, to format: FileFormat, ffmpeg: FFmpeg? = nil) async throws -> URL {
        let results = try await convert(source, to: format, ffmpeg: ffmpeg)
        XCTAssertEqual(results.count, 1)
        let result = try XCTUnwrap(results.first)
        XCTAssertEqual(result.pathExtension, format.fileExtension)
        return result
    }
}

@MainActor
func makeContext() -> ModuleContext {
    ModuleContext(
        preferences: PreferencesStore(defaults: MemoryDefaults()), notices: NoticeCenter(), hotKeys: HotKeyCenter(),
        island: IslandState(), storageDirectory: FileManager.default.temporaryDirectory
    )
}

@MainActor
func eventually(_ message: String, _ condition: () -> Bool) async throws {
    for _ in 0 ..< 600 {
        if condition() { return }
        try await Task.sleep(for: .milliseconds(5))
    }
    XCTFail("Timed out: \(message)")
}
