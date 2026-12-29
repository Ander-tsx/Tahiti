@testable import TahitiShell
import TahitiTestSupport
import XCTest

@MainActor
final class UpdateTests: XCTestCase {
    private let updater = FakeUpdater()
    private let store = makeStore()
    private lazy var context = makeContext(store: store)

    func testTheMenuOffersTheVersionThatWasFound() {
        let actions = MenuActions(island: context.island, updater: updater) { _ in }
        XCTAssertFalse(actions.updateItem().title.contains("2.0"))
        updater.availableVersion = "2.0"
        XCTAssertTrue(actions.updateItem().title.contains("2.0"))
        actions.checkForUpdates(nil)
        XCTAssertEqual(updater.checks, 1)
    }

    func testUpdatingFromTheIslandClosesIt() throws {
        let model = IslandModel(
            registry: ModuleRegistry(modules: [FakeModule("a")], store: store), context: context,
            geometry: IslandGeometry(screen: .plain)
        )
        model.updater = updater
        updater.availableVersion = "2.0"
        context.island.expand()
        try snapshot(
            IslandRootView(model: model),
            size: model.geometry.windowFrame.size,
            name: "update",
            background: .gray
        )
        model.update()
        XCTAssertFalse(context.island.isExpanded)
        XCTAssertEqual(updater.checks, 1)
    }
}
