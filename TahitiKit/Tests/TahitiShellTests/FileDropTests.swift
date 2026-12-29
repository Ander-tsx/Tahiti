import SwiftUI
import TahitiCore
@testable import TahitiShell
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
private final class FakeReceiver: FileReceiver {
    let descriptor = ModuleDescriptor(id: "receiver", title: "Receiver", symbolName: "tray")
    var opensForFiles = true
    private(set) var files: [URL] = []

    func receive(_ files: [URL]) { self.files += files }
    func makeContentView() -> AnyView { AnyView(Color.clear) }
}

@MainActor
final class FileDropTests: XCTestCase {
    private let receiver = FakeReceiver()
    private lazy var store = makeStore()
    private lazy var context = makeContext(store: store)
    private lazy var registry = ModuleRegistry(modules: [FakeModule("first"), receiver], store: store)
    private lazy var model = IslandModel(
        registry: registry, context: context, geometry: IslandGeometry(screen: .plain, appearance: IslandAppearance())
    )

    func testDroppingAFileOpensItsFeature() throws {
        let file = URL(filePath: "/System/Library/CoreServices/SystemVersion.plist")
        try FakeDrop(files: [file]).perform(on: IslandRootView(model: model), size: model.geometry.windowFrame.size) {
            !receiver.files.isEmpty
        }
        XCTAssertEqual(receiver.files.map(\.path), [file.path])
        XCTAssertTrue(context.island.isExpanded)
        XCTAssertEqual(context.island.selectedModuleID, "receiver")
    }

    func testOnlyAnEnabledAndWillingFeatureReceivesFiles() {
        let file = URL(filePath: "/tmp/a.png")
        XCTAssertFalse(model.receive([]))
        XCTAssertFalse(model.receive([URL(string: "https://example.com").unsafelyUnwrapped]))
        receiver.opensForFiles = false
        XCTAssertNil(registry.fileReceiver)
        XCTAssertFalse(model.receive([file]))
        receiver.opensForFiles = true
        registry.setEnabled(false, id: "receiver")
        XCTAssertFalse(model.receive([file]))
        XCTAssertFalse(context.island.isExpanded)
    }

    func testClickingElsewhereIsIgnoredOnlyWhileOpen() {
        context.island.expand()
        context.island.ignoresOutsideClicks = true
        context.island.collapse()
        XCTAssertFalse(context.island.ignoresOutsideClicks)
    }
}
