import AppKit
@testable import Converter
import PDFKit
import XCTest

final class DocumentAndTableTests: XCTestCase {
    func testDocumentsKeepTheirWordsInEveryFormat() async throws {
        let samples = try Samples()
        let source = try samples.write("Tahití está al sur.\nSegunda línea", "Viaje.txt")
        for format in [FileFormat.docx, .odt, .rtf, .html] {
            let result = try await samples.convertOne(source, to: format)
            let back = try await samples.convertOne(result, to: .txt)
            let text = try String(contentsOf: back, encoding: .utf8)
            XCTAssertTrue(text.contains("Tahití está al sur."), "\(format.title): \(text)")
        }
        let pdf = try await samples.convertOne(source, to: .pdf)
        XCTAssertTrue(PDFDocument(url: pdf)?.string?.contains("Segunda línea") ?? false)
    }

    func testMarkdownIsStyled() async throws {
        let markdown = "# Plan\n\nBring **water** and `rope`.\n\n- one\n- two\n\n1. first\n\n> quote"
        let styled = try MarkdownStyler.styled(markdown)
        XCTAssertEqual(styled.string, "Plan\nBring water and rope.\n•\tone\n•\ttwo\n1.\tfirst\nquote")
        let heading = try XCTUnwrap(styled.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)
        XCTAssertEqual(heading.pointSize, 26)
        let bold = (styled.string as NSString).range(of: "water").location
        let font = try XCTUnwrap(styled.attribute(.font, at: bold, effectiveRange: nil) as? NSFont)
        XCTAssertTrue(NSFontManager.shared.traits(of: font).contains(.boldFontMask))

        let samples = try Samples()
        let result = try await samples.convertOne(samples.write(markdown, "Plan.md"), to: .docx)
        let text = try NSAttributedString(url: result, options: [:], documentAttributes: nil).string
        XCTAssertFalse(text.contains("**"))
        XCTAssertTrue(text.contains("water"))
    }

    func testTablesTravelThroughJSON() async throws {
        let samples = try Samples()
        let csv = "name,count,code,note\nAna,3,007,\"a, \"\"b\"\"\nc\"\nLuis,2.5,12,\n"
        let json = try await samples.convertOne(samples.write(csv, "Crew.csv"), to: .json)
        let text = try String(contentsOf: json, encoding: .utf8)
        XCTAssertTrue(text.contains(#""count": 3"#) && text.contains(#""code": "007""#), text)
        let records = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: json)) as? [[String: Any]])
        XCTAssertEqual(records.first?["note"] as? String, "a, \"b\"\nc")
        let back = try await samples.convertOne(json, to: .csv)
        let rows = try DelimitedText.rows(in: String(contentsOf: back, encoding: .utf8))
        XCTAssertEqual(rows, try DelimitedText.rows(in: csv))
    }

    func testSemicolonsAndTabs() async throws {
        XCTAssertEqual(try DelimitedText.rows(in: "a;b\r\n1,5;2\r\n"), [["a", "b"], ["1,5", "2"]])
        let samples = try Samples()
        let tsv = try await samples.convertOne(samples.write("a,b\n1,2\n", "T.csv"), to: .tsv)
        XCTAssertEqual(try String(contentsOf: tsv, encoding: .utf8), "a\tb\r\n1\t2\r\n")
    }

    func testPropertyListsAndNulls() async throws {
        let samples = try Samples()
        let source = try samples.write(#"[{"a": null, "b": 1}]"#, "N.json")
        let list = try await samples.convertOne(source, to: .plist)
        let value = try PropertyListSerialization.propertyList(from: Data(contentsOf: list), format: nil)
        XCTAssertEqual(value as? [[String: Int]], [["b": 1]])
        let json = try await samples.convertOne(list, to: .json)
        XCTAssertTrue(try String(contentsOf: json, encoding: .utf8).contains("\"b\" : 1"))
        do {
            _ = try await samples.convert(samples.write("[1, 2]", "L.json"), to: .csv)
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? ConversionError, .notATable)
        }
    }
}
