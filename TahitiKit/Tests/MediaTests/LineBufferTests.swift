@testable import Media
import XCTest

final class LineBufferTests: XCTestCase {
    func testJoinsLinesSplitAcrossChunks() {
        var buffer = LineBuffer()
        XCTAssertEqual(buffer.append(Data("fir".utf8)), [])
        XCTAssertEqual(strings(buffer.append(Data("st\nsecond\nthi".utf8))), ["first", "second"])
        XCTAssertEqual(strings(buffer.append(Data("rd\n".utf8))), ["third"])
    }

    func testKeepsMultibyteCharactersSplitAcrossChunks() {
        var buffer = LineBuffer()
        let bytes = Data("Tahití\n".utf8)
        XCTAssertEqual(buffer.append(bytes.prefix(6)), [])
        XCTAssertEqual(strings(buffer.append(bytes.dropFirst(6))), ["Tahití"])
    }

    func testSkipsEmptyLines() {
        var buffer = LineBuffer()
        XCTAssertEqual(strings(buffer.append(Data("\n\na\n\n".utf8))), ["a"])
    }

    func testDropsOversizedLineAndRecovers() {
        var buffer = LineBuffer(maximumLineLength: 4)
        XCTAssertEqual(buffer.append(Data("123456".utf8)), [])
        XCTAssertEqual(buffer.append(Data("78".utf8)), [])
        XCTAssertEqual(strings(buffer.append(Data("9\nok\n".utf8))), ["ok"])
    }

    private func strings(_ lines: [Data]) -> [String] {
        lines.compactMap { String(bytes: $0, encoding: .utf8) }
    }
}
