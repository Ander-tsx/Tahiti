import TahitiCore
import XCTest

final class ModuleLayoutTests: XCTestCase {
    func testSavedOrderComesFirstAndNewModulesAreAppended() {
        let layout = ModuleLayout(order: ["b", "removed", "a"])

        XCTAssertEqual(layout.arranged(["a", "b", "c"]), ["b", "a", "c"])
    }

    func testANewFirstModuleLeadsASavedOrder() {
        let layout = ModuleLayout(order: ["b", "a"])

        XCTAssertEqual(layout.arranged(["home", "a", "b", "c"]), ["home", "b", "a", "c"])
        XCTAssertEqual(ModuleLayout(order: ["a", "home"]).arranged(["home", "a"]), ["a", "home"])
    }

    func testDisabledModulesAreExcluded() {
        let layout = ModuleLayout(order: ["b"], disabledIDs: ["a"])

        XCTAssertEqual(layout.enabled(["a", "b", "c"]), ["b", "c"])
    }
}
