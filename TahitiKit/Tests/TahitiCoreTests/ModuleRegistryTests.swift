@testable import TahitiCore
import XCTest

final class ModuleRegistryTests: XCTestCase {
    private let media = ModuleDescriptor(id: "media", title: "Media", symbolName: "play.fill")
    private let clipboard = ModuleDescriptor(id: "clipboard", title: "Clipboard", symbolName: "doc.on.clipboard")

    func testRegisteringKeepsOrderAndIgnoresDuplicates() {
        var registry = ModuleRegistry()
        registry.register(media)
        registry.register(clipboard)
        registry.register(media)

        XCTAssertEqual(registry.modules, [media, clipboard])
    }

    func testDisabledModulesAreExcludedUntilEnabledAgain() {
        var registry = ModuleRegistry(disabledIDs: [media.id])
        registry.register(media)
        registry.register(clipboard)

        XCTAssertEqual(registry.enabledModules, [clipboard])

        registry.setEnabled(true, id: media.id)

        XCTAssertEqual(registry.enabledModules, [media, clipboard])
    }
}
