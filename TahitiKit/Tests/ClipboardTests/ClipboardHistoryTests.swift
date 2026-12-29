@testable import Clipboard
import XCTest

final class ClipboardHistoryTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func item(_ text: String, age: TimeInterval = 0, bytes: Int = 10, isPinned: Bool = false) -> ClipboardItem {
        ClipboardItem(
            kind: .text, fingerprint: text, text: text, byteCount: bytes, copiedAt: now.addingTimeInterval(-age),
            isPinned: isPinned
        )
    }

    func testDuplicateMovesToFrontAndKeepsIdentity() {
        let first = item("a", isPinned: true)
        var history = ClipboardHistory(items: [item("b"), first])
        let stored = history.insert(item("a"))
        XCTAssertEqual(history.items.map(\.text), ["a", "b"])
        XCTAssertEqual(stored.id, first.id)
        XCTAssertTrue(stored.isPinned)
    }

    func testLimitsSpareNewestAndPinned() {
        var history = ClipboardHistory(items: [
            item("a"), item("b"), item("c"), item("pinned", age: 9999, bytes: 9999, isPinned: true),
        ])
        history.enforce(ClipboardLimits(maximumItems: 2, maximumAge: 100, maximumBytes: 1000), now: now)
        XCTAssertEqual(history.items.map(\.text), ["a", "b", "pinned"])
        history.enforce(ClipboardLimits(maximumItems: 9, maximumAge: nil, maximumBytes: 15), now: now)
        XCTAssertEqual(history.items.map(\.text), ["a", "pinned"])
    }

    func testAgeLimit() {
        var history = ClipboardHistory(items: [item("new", age: 50), item("old", age: 150)])
        history.enforce(ClipboardLimits(maximumItems: 9, maximumAge: 100, maximumBytes: 1000), now: now)
        XCTAssertEqual(history.items.map(\.text), ["new"])
    }

    func testClearKeepsPinned() {
        var history = ClipboardHistory(items: [item("a"), item("b", isPinned: true)])
        history.removeUnpinned()
        XCTAssertEqual(history.items.map(\.text), ["b"])
    }

    func testSearchIgnoresCaseAndDiacritics() {
        XCTAssertTrue(item("Café en Tahití").matches("cafe"))
        XCTAssertFalse(item("Café").matches("tea"))
    }
}
