import SwiftUI
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
final class NoticeCenterTests: XCTestCase {
    func testNoticesQueueInOrder() {
        let center = NoticeCenter()
        center.post(Notice(symbolName: "1.circle", title: "First"))
        center.post(Notice(symbolName: "2.circle", title: "Second"))
        XCTAssertEqual(center.current?.title, "First")

        center.dismiss()
        XCTAssertEqual(center.current?.title, "Second")

        center.dismiss()
        XCTAssertNil(center.current)
    }

    func testMatchingKeyReplacesVisibleNotice() {
        let center = NoticeCenter()
        center.post(Notice(symbolName: "speaker", title: "Volume", level: 0.2, replacementKey: "volume"))
        center.post(Notice(symbolName: "speaker", title: "Volume", level: 0.4, replacementKey: "volume"))
        XCTAssertEqual(center.current?.level, 0.4)

        center.dismiss()
        XCTAssertNil(center.current)
    }

    func testNoticeExpires() async throws {
        let center = NoticeCenter()
        center.post(Notice(symbolName: "1.circle", title: "Short", duration: 0.05))
        try await Task.sleep(for: .seconds(0.4))
        XCTAssertNil(center.current)
    }

    func testDesignSystemSnapshot() throws {
        let view = HStack {
            Button("Primary") {}.buttonStyle(IslandButtonStyle(isProminent: true))
            Button("Secondary") {}.buttonStyle(IslandButtonStyle())
        }
        try snapshot(view, size: CGSize(width: 240, height: 60), name: "design-system")
    }
}
