import TahitiCore
import XCTest

final class ModuleLayoutTests: XCTestCase {
    func testSavedOrderComesFirstAndNewModulesAreAppended() {
        let layout = ModuleLayout(order: ["b", "removed", "a"])

        XCTAssertEqual(layout.arranged(["a", "b", "c"]), ["b", "a", "c"])
    }

    func testDisabledModulesAreExcluded() {
        let layout = ModuleLayout(order: ["b"], disabledIDs: ["a"])

        XCTAssertEqual(layout.enabled(["a", "b", "c"]), ["b", "c"])
    }
}
