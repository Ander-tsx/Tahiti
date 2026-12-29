import AppKit
@testable import Converter
import SwiftUI
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
final class ConverterModuleTests: XCTestCase {
    func testFormatsFitEveryFile() {
        let opus = FFmpeg(url: URL(filePath: "/x"), encoders: ["libopus"])
        func formats(_ names: String..., ffmpeg: FFmpeg? = nil) -> [FileFormat] {
            FileFormat.common(to: names.map { URL(filePath: "/tmp/\($0)") }, ffmpeg: ffmpeg)
        }
        XCTAssertFalse(formats("a.png").contains(.png))
        XCTAssertFalse(formats("a.jpeg").contains(.jpeg))
        XCTAssertTrue(formats("a.png", "b.jpg").contains(.png))
        XCTAssertTrue(formats("a.wav").contains(.mp3))
        XCTAssertFalse(formats("a.wav").contains(.opus))
        XCTAssertTrue(formats("a.wav", ffmpeg: opus).contains(.opus))
        XCTAssertEqual(formats("a.mkv"), [])
        XCTAssertEqual(formats("a.png", "b.wav"), [])
        XCTAssertEqual(formats("a.png", "b.pdf"), [.jpeg, .png, .heic, .tiff])
        XCTAssertNil(FileKind(URL(filePath: "/tmp/a.zip")))
        XCTAssertEqual(FileKind(URL(filePath: "/tmp/a.CR2")), .image)
        XCTAssertEqual(FileKind(URL(filePath: "/tmp/a.ts")), .video)
    }

    func testDropConvertAndClear() async throws {
        let samples = try Samples()
        let context = makeContext()
        let controller = ConverterController(context: context, workspace: samples.folder.appending(path: "Work"))
        try controller.receive([samples.image(), samples.write("x", "Notes.zip")])
        XCTAssertEqual(controller.files.map(\.lastPathComponent), ["Beach.png"])
        XCTAssertNotNil(controller.message)
        controller.format = .heic
        controller.start()
        try await eventually("conversion ends") { if case .finished = controller.phase { true } else { false } }
        guard case let .finished(results) = controller.phase,
              let result = results.first else { return XCTFail("No result") }
        XCTAssertEqual(result.lastPathComponent, "Beach.heic")
        XCTAssertNil(controller.message)
        XCTAssertEqual(context.notices.current?.detail, "Beach.heic")

        try controller.receive([samples.image("Other.png")])
        XCTAssertEqual(controller.phase, .choosing)
        XCTAssertFalse(FileManager.default.fileExists(atPath: result.path))
        XCTAssertEqual(controller.format, .heic, "The last choice is remembered")
    }

    func testCopiedResultsOutliveTheNextConversion() async throws {
        let samples = try Samples()
        let controller = ConverterController(context: makeContext(), workspace: samples.folder.appending(path: "Work"))
        try controller.receive([samples.image()])
        controller.format = .heic
        controller.start()
        try await eventually("conversion ends") { if case .finished = controller.phase { true } else { false } }
        guard case let .finished(results) = controller.phase,
              let result = results.first else { return XCTFail("No result") }
        controller.receive(results)
        XCTAssertEqual(controller.phase, .finished(results), "Its own results are not new files")
        controller.setDragging(true)
        controller.setDragging(false)
        controller.clear()
        XCTAssertTrue(FileManager.default.fileExists(atPath: result.path))
        controller.activate()
        XCTAssertFalse(FileManager.default.fileExists(atPath: result.path))
    }

    func testDroppingFilesOnTheConverter() throws {
        let samples = try Samples()
        let controller = ConverterController(context: makeContext(), workspace: samples.folder.appending(path: "Work"))
        let image = try samples.image()
        let sound = try samples.sound()
        try FakeDrop(files: [image, sound]).perform(
            on: ConverterView(controller: controller),
            size: IslandMetrics.contentSize
        ) {
            !controller.files.isEmpty
        }
        XCTAssertEqual(Set(controller.files.map(\.lastPathComponent)), ["Beach.png", "Waves.wav"])
    }

    func testFailuresAreExplainedAndTheRestIsKept() async throws {
        let samples = try Samples()
        let controller = ConverterController(context: makeContext(), workspace: samples.folder.appending(path: "Work"))
        try controller.receive([samples.write("no", "Broken.png"), samples.image()])
        controller.format = .jpeg
        controller.start()
        try await eventually("conversion ends") { if case .finished = controller.phase { true } else { false } }
        guard case let .finished(results) = controller.phase else { return }
        XCTAssertEqual(results.map(\.lastPathComponent), ["Beach.jpg"])
        XCTAssertTrue(controller.message?.contains("Broken.png") ?? false)
    }

    func testCancelReturnsToTheChoice() throws {
        let samples = try Samples()
        let controller = ConverterController(
            context: makeContext(),
            workspace: samples.folder.appending(path: "Work")
        ) { _ in
            try await Task.sleep(for: .seconds(30))
            return []
        }
        try controller.receive([samples.image()])
        controller.start()
        controller.cancel()
        XCTAssertEqual(controller.phase, .choosing)
        XCTAssertEqual(controller.files.count, 1)
    }

    func testSnapshots() async throws {
        let samples = try Samples()
        let controller = ConverterController(context: makeContext(), workspace: samples.folder.appending(path: "Work"))
        func render(_ name: String) throws {
            try snapshot(
                ConverterView(controller: controller),
                size: IslandMetrics.contentSize,
                name: "converter-\(name)"
            )
        }
        let module = ConverterModule(controller: controller)
        try render("empty")
        try snapshotFitted(module, name: "converter")
        try snapshotWidgets(module, name: "converter")
        await controller.findFFmpeg()
        try controller.receive([samples.image(), samples.image("A very long name for a photo.jpg")])
        controller.format = .webp
        try render("image")
        try snapshotFitted(module, name: "converter-image")
        controller.clear()
        try controller.receive([samples.write("x", "Interview.mov")])
        try render("video")
        controller.clear()
        try controller.receive([samples.image()])
        controller.format = .heic
        controller.start()
        try render("converting")
        try snapshotFitted(module, name: "converter-converting")
        try await eventually("conversion ends") { if case .finished = controller.phase { true } else { false } }
        try render("finished")
        try snapshotFitted(module, name: "converter-finished")
        let settings = ConverterSettingsView(controller: controller)
        try snapshot(
            settings,
            size: CGSize(width: 520, height: 420),
            name: "converter-settings",
            background: Color(white: 0.15)
        )
    }
}
