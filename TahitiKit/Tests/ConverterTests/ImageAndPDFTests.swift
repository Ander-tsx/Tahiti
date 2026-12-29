import AppKit
@testable import Converter
import ImageIO
import PDFKit
import XCTest

final class ImageAndPDFTests: XCTestCase {
    private func size(of url: URL) throws -> CGSize {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        return CGSize(width: image.width, height: image.height)
    }

    func testImagesKeepTheirSizeInEveryFormat() async throws {
        let samples = try Samples()
        let source = try samples.image()
        for format in [FileFormat.jpeg, .heic, .tiff, .gif, .bmp] {
            let result = try await samples.convertOne(source, to: format)
            XCTAssertEqual(try size(of: result), CGSize(width: 120, height: 80), format.title)
        }
        let pdf = try await samples.convertOne(source, to: .pdf)
        XCTAssertEqual(PDFDocument(url: pdf)?.page(at: 0)?.bounds(for: .mediaBox).size, CGSize(width: 120, height: 80))
    }

    func testIconsHoldSeveralSquareSizes() async throws {
        let samples = try Samples()
        let source = try samples.image()
        for (format, sizes) in [(FileFormat.ico, 5), (.icns, 6)] {
            let result = try await samples.convertOne(source, to: format)
            let icon = try XCTUnwrap(CGImageSourceCreateWithURL(result as CFURL, nil))
            XCTAssertEqual(CGImageSourceGetCount(icon), sizes)
            let first = try size(of: result)
            XCTAssertEqual(first.width, first.height)
        }
    }

    func testTransparencyTurnsWhiteInJPEG() async throws {
        let samples = try Samples()
        let result = try await samples.convertOne(samples.image(), to: .jpeg)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(data: Data(contentsOf: result)))
        let corner = try XCTUnwrap(bitmap.colorAt(x: 110, y: 40)?.usingColorSpace(.sRGB))
        XCTAssertGreaterThan(corner.redComponent, 0.97)
        XCTAssertGreaterThan(corner.blueComponent, 0.97)
    }

    func testRotationIsAppliedOnce() async throws {
        let samples = try Samples()
        let plain = try samples.image("Plain.jpg")
        let rotated = samples.folder.appending(path: "Rotated.jpg")
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(plain as CFURL, nil))
        let writer = try XCTUnwrap(CGImageDestinationCreateWithURL(rotated as CFURL, "public.jpeg" as CFString, 1, nil))
        CGImageDestinationAddImageFromSource(writer, source, 0, [kCGImagePropertyOrientation: 6] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(writer))
        let result = try await samples.convertOne(rotated, to: .png)
        XCTAssertEqual(try size(of: result), CGSize(width: 80, height: 120))
        let again = try XCTUnwrap(CGImageSourceCreateWithURL(result as CFURL, nil))
        let properties = CGImageSourceCopyPropertiesAtIndex(again, 0, nil) as? [CFString: Any]
        XCTAssertEqual(properties?[kCGImagePropertyOrientation] as? Int ?? 1, 1)
    }

    func testVectorImagesAreDrawnLarge() async throws {
        let samples = try Samples()
        let source = try samples.write(
            #"<svg xmlns="http://www.w3.org/2000/svg" width="20" height="10"><rect width="20" height="10"/></svg>"#,
            "Logo.svg"
        )
        let result = try await samples.convertOne(source, to: .png)
        XCTAssertEqual(try size(of: result), CGSize(width: 1024, height: 512))
    }

    func testPDFPagesBecomeNumberedImagesAndText() async throws {
        let samples = try Samples()
        let text = (1 ... 120).map { "Line \($0) of the logbook" }.joined(separator: "\n")
        let pdf = try await samples.convertOne(samples.write(text, "Log.txt"), to: .pdf)
        let pages = try XCTUnwrap(PDFDocument(url: pdf)?.pageCount)
        XCTAssertGreaterThan(pages, 1)
        let images = try await samples.convert(pdf, to: .png)
        XCTAssertEqual(images.count, pages)
        XCTAssertEqual(images.first?.lastPathComponent, "Log 1.png")
        let plain = try await samples.convertOne(pdf, to: .txt)
        let written = try String(contentsOf: plain, encoding: .utf8)
        XCTAssertTrue(written.contains("Line 1 of") && written.contains("Line 120 of"))
        let word = try await samples.convertOne(pdf, to: .docx)
        let content = try NSAttributedString(url: word, options: [:], documentAttributes: nil).string
        XCTAssertTrue(content.contains("Line 120 of"))
    }

    func testPicturesInPDFHaveNoText() async throws {
        let samples = try Samples()
        let pdf = try await samples.convertOne(samples.image(), to: .pdf)
        do {
            _ = try await samples.convert(pdf, to: .txt)
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? ConversionError, .noText)
        }
    }

    func testBrokenFilesFail() async throws {
        let samples = try Samples()
        for (name, format) in [("a.png", FileFormat.jpeg), ("a.pdf", .png), ("a.wav", .m4a), ("a.mov", .mp4)] {
            let source = try samples.write("not really", name)
            do {
                _ = try await samples.convert(source, to: format)
                XCTFail("\(name) should fail")
            } catch {}
        }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: samples.results.path), [])
    }
}
