import TahitiUI
import XCTest

@MainActor
final class IslandStateTests: XCTestCase {
    func testPinsAreIndependentAndClearedByCollapsing() {
        let island = IslandState()
        island.expand()
        island.setPinned(true, by: "search")
        island.setPinned(true, by: "drag")
        island.setPinned(false, by: "drag")
        XCTAssertTrue(island.isPinned)
        island.isPinned = false
        XCTAssertTrue(island.isPinned)
        island.collapse()
        XCTAssertFalse(island.isPinned)
    }

    func testRepeatedRequestsAreCounted() {
        let island = IslandState()
        island.expand()
        island.expand(moduleID: "a")
        XCTAssertEqual(island.expansionCount, 2)
        island.toggle(moduleID: "a")
        XCTAssertFalse(island.isExpanded)
        XCTAssertEqual(island.expansionCount, 2)
    }
}
