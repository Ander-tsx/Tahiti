import AVFoundation
@testable import Converter
import ImageIO
import XCTest

final class SoundAndVideoTests: XCTestCase {
    func testSoundKeepsItsLengthInEveryFormat() async throws {
        let samples = try Samples()
        for rate in [44100.0, 96000] {
            let source = try samples.sound("Waves \(Int(rate)).wav", rate: rate)
            for format in [FileFormat.m4a, .alac, .aiff, .flac] {
                let result = try await samples.convertOne(source, to: format)
                let file = try AVAudioFile(forReading: result)
                let seconds = Double(file.length) / file.fileFormat.sampleRate
                XCTAssertEqual(seconds, 0.5, accuracy: 0.08, "\(format.title) at \(rate)")
            }
        }
    }

    func testVideoFormats() async throws {
        let samples = try Samples()
        let source = try await samples.video()
        for format in [FileFormat.mp4, .hevc] {
            let result = try await samples.convertOne(source, to: format)
            let asset = AVURLAsset(url: result)
            let length = try await asset.load(.duration).seconds
            XCTAssertEqual(length, 0.5, accuracy: 0.1, format.title)
            let playable = try await asset.load(.isPlayable)
            XCTAssertTrue(playable)
        }
        let gif = try await samples.convertOne(source, to: .gif)
        let frames = try CGImageSourceGetCount(XCTUnwrap(CGImageSourceCreateWithURL(gif as CFURL, nil)))
        XCTAssertEqual(frames, 6)
        do {
            _ = try await samples.convert(source, to: .m4a)
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? ConversionError, .noSound)
        }
    }

    func testMP3NeedsNothingInstalled() async throws {
        let samples = try Samples()
        for (rate, expected) in [(44100.0, 44100.0), (48000, 48000), (96000, 44100)] {
            let source = try samples.sound("Song \(Int(rate)).wav", rate: rate, seconds: 2)
            let sizes = try await [Quality.small, .best].asyncMap { quality in
                let result = try await samples.convert(source, to: .mp3, quality: quality)[0]
                let file = try AVAudioFile(forReading: result)
                XCTAssertEqual(file.fileFormat.sampleRate, expected)
                XCTAssertEqual(Double(file.length) / expected, 2, accuracy: 0.08)
                return try Data(contentsOf: result).count
            }
            XCTAssertLessThan(sizes[0], sizes[1])
        }
        let clip = try await samples.video()
        do {
            _ = try await samples.convert(clip, to: .mp3)
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? ConversionError, .noSound)
        }
    }

    func testMP3KeepsTheSongsName() async throws {
        let samples = try Samples()
        let tagged = samples.folder.appending(path: "Tagged.m4a")
        let session = try XCTUnwrap(AVAssetExportSession(
            asset: AVURLAsset(url: samples.sound()), presetName: AVAssetExportPresetAppleM4A
        ))
        let title = AVMutableMetadataItem()
        title.identifier = .commonIdentifierTitle
        title.value = "Canción del mar" as NSString
        session.metadata = [title]
        session.outputURL = tagged
        session.outputFileType = .m4a
        await session.export()
        let result = try await samples.convertOne(tagged, to: .mp3)
        let items = try await AVURLAsset(url: result).load(.commonMetadata)
        let name = try await items.first { $0.commonKey == .commonKeyTitle }?.load(.stringValue)
        XCTAssertEqual(name, "Canción del mar")
    }

    func testFormatsFromFFmpeg() async throws {
        guard let ffmpeg = await FFmpeg.find(),
              ffmpeg.encoders.isSuperset(of: FileFormat.allCases.compactMap(\.encoder))
        else { throw XCTSkip("ffmpeg is not installed, or lacks some encoder") }
        let samples = try Samples()
        let sound = try samples.sound()
        for format in [FileFormat.ogg, .opus] {
            let result = try await samples.convertOne(sound, to: format, ffmpeg: ffmpeg)
            let back = try await samples.convertOne(result, to: .wav, ffmpeg: ffmpeg)
            let file = try AVAudioFile(forReading: back)
            XCTAssertEqual(Double(file.length) / file.fileFormat.sampleRate, 0.5, accuracy: 0.1, format.title)
        }
        let webp = try await samples.convertOne(samples.image(), to: .webp, ffmpeg: ffmpeg)
        XCTAssertNotNil(CGImageSourceCreateWithURL(webp as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex(
            $0,
            0,
            nil
        ) })
        let clip = try await samples.video()
        for format in [FileFormat.webm, .mkv] {
            let result = try await samples.convertOne(clip, to: format, ffmpeg: ffmpeg)
            let back = try await samples.convertOne(result, to: .mp4, ffmpeg: ffmpeg)
            let length = try await AVURLAsset(url: back).load(.duration).seconds
            XCTAssertEqual(length, 0.5, accuracy: 0.15, format.title)
        }
    }

    func testEncoderListIsParsed() {
        let list = "Encoders:\n ------\n V....D libwebp  WebP\n A....D libmp3lame  MP3"
        XCTAssertTrue(FFmpeg.encoders(in: list).isSuperset(of: ["libwebp", "libmp3lame"]))
    }

    func testCancellingStopsATool() async throws {
        let task = Task { try await ToolRunner.run(URL(filePath: "/bin/sleep"), ["30"]) }
        try await Task.sleep(for: .milliseconds(150))
        let start = ContinuousClock.now
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("Expected a cancellation")
        } catch is CancellationError {}
        XCTAssertLessThan(ContinuousClock.now - start, .seconds(3))
    }
}

private extension Array {
    func asyncMap<Result>(_ transform: (Element) async throws -> Result) async rethrows -> [Result] {
        var results: [Result] = []
        for element in self { try await results.append(transform(element)) }
        return results
    }
}
