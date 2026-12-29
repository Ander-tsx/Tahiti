@testable import Clipboard
import XCTest

final class ClipboardAnalyzerTests: XCTestCase {
    private func item(_ entries: [String: Data]...) -> ClipboardItem? {
        let payload = ClipboardPayload(entries: entries.map { $0.map { .init(type: $0, data: $1) } })
        return ClipboardAnalyzer.item(for: payload, source: nil, date: .now)
    }

    private func kind(_ text: String) -> ClipboardKind? {
        item([ClipboardTypes.utf8Text: Data(text.utf8)])?.kind
    }

    func testTextKinds() {
        XCTAssertEqual(kind("Hello there"), .text)
        XCTAssertEqual(kind("https://example.com/path?q=1"), .link)
        XCTAssertEqual(kind("  mailto:a@example.com\n"), .link)
        XCTAssertEqual(kind("see https://example.com"), .text)
        XCTAssertEqual(kind("note:something"), .text)
        XCTAssertEqual(kind("#40D6C9"), .color)
        XCTAssertEqual(kind("123456"), .text)
        XCTAssertNil(kind(" \n "))
    }

    func testRichTextKeepsPlainFingerprint() {
        let plain = item([ClipboardTypes.utf8Text: Data("Hi".utf8)])
        let rich = item([ClipboardTypes.utf8Text: Data("Hi".utf8), ClipboardTypes.rtf: Data("{\\rtf1 Hi}".utf8)])
        XCTAssertEqual(rich?.kind, .richText)
        XCTAssertEqual(plain?.fingerprint, rich?.fingerprint)
    }

    func testRTFWithoutPlainText() {
        XCTAssertEqual(item([ClipboardTypes.rtf: Data("{\\rtf1\\ansi Hi}".utf8)])?.text, "Hi")
    }

    func testImageAndUnreadableImage() throws {
        let image = try item(["public.png": pngData(), ClipboardTypes.html: Data("<img>".utf8)])
        XCTAssertEqual(image?.kind, .image)
        XCTAssertEqual(image?.pixelSize, .init(width: 64, height: 40))
        XCTAssertNil(item(["public.png": Data("not an image".utf8)]))
    }

    func testFiles() {
        let files = item(
            [ClipboardTypes.fileURL: Data("file:///tmp/a%20b.txt".utf8)],
            [ClipboardTypes.fileURL: Data("file:///tmp/c.txt".utf8)]
        )
        XCTAssertEqual(files?.kind, .file)
        XCTAssertEqual(files?.filePaths, ["/tmp/a b.txt", "/tmp/c.txt"])
        XCTAssertEqual(files?.text, "a b.txt\nc.txt")
    }

    func testHexColors() throws {
        let short = try XCTUnwrap(HexColor("#fff"))
        XCTAssertEqual([short.red, short.green, short.blue, short.opacity], [1, 1, 1, 1])
        XCTAssertEqual(try XCTUnwrap(HexColor("#00000080")).opacity, 0.5, accuracy: 0.01)
        for invalid in ["fff", "#ff", "#ggg", "#1234567", "#"] {
            XCTAssertNil(HexColor(invalid), invalid)
        }
    }
}
