import TahitiCore
@testable import TahitiShell
import TahitiUI
import XCTest

@MainActor
final class ModuleRegistryTests: XCTestCase {
    private let modules = ["a", "b", "c"].map { FakeModule($0) }

    private func ids(_ modules: [any IslandModule]) -> [String] {
        modules.map(\.descriptor.id)
    }

    func testTogglingDrivesLifecycleOnce() {
        let registry = ModuleRegistry(modules: modules, store: makeStore())
        registry.setEnabled(false, id: "b")
        XCTAssertEqual(modules.map(\.activations), [0, 0, 0])
        registry.start()
        registry.start()
        XCTAssertEqual(modules.map(\.activations), [1, 0, 1])
        registry.setEnabled(true, id: "b")
        registry.setEnabled(false, id: "a")
        XCTAssertEqual(modules.map(\.activations), [1, 1, 1])
        XCTAssertEqual(modules.map(\.deactivations), [1, 0, 0])
        registry.stop()
        registry.stop()
        XCTAssertEqual(modules.map(\.deactivations), [1, 1, 1])
    }

    func testLayoutPersists() {
        let store = makeStore()
        let registry = ModuleRegistry(modules: modules, store: store)
        registry.move(fromOffsets: [2], toOffset: 0)
        registry.setEnabled(false, id: "a")
        let restored = ModuleRegistry(modules: modules, store: store)
        XCTAssertEqual(ids(restored.arranged), ["c", "a", "b"])
        XCTAssertEqual(ids(restored.enabled), ["c", "b"])
    }

    func testSelectionFallsBackToFirstEnabled() {
        let registry = ModuleRegistry(modules: modules, store: makeStore())
        registry.setEnabled(false, id: "a")
        XCTAssertEqual(registry.selection(for: "c")?.descriptor.id, "c")
        XCTAssertEqual(registry.selection(for: "a")?.descriptor.id, "b")
        XCTAssertEqual(registry.selection(for: nil)?.descriptor.id, "b")
    }

    func testFeaturedActivityPrefersPriorityThenOrder() {
        let registry = ModuleRegistry(modules: modules, store: makeStore())
        XCTAssertNil(registry.featured)
        modules[0].liveActivity = .text("a", priority: .ambient)
        modules[1].liveActivity = .text("b", priority: .ongoing)
        modules[2].liveActivity = .text("c", priority: .ongoing)
        XCTAssertEqual(registry.featured?.module.descriptor.id, "b")
        registry.move(fromOffsets: [2], toOffset: 0)
        XCTAssertEqual(registry.featured?.module.descriptor.id, "c")
        registry.setEnabled(false, id: "c")
        XCTAssertEqual(registry.featured?.module.descriptor.id, "b")
    }

    func testModeAndTabNavigation() {
        let store = makeStore()
        let context = makeContext(store: store)
        let model = IslandModel(
            registry: ModuleRegistry(modules: modules, store: store), context: context,
            geometry: IslandGeometry(screen: .plain)
        )
        XCTAssertEqual(model.mode.kind, .idle)
        modules[0].liveActivity = .text("a", priority: .ambient)
        XCTAssertEqual(model.mode.kind, .activity)
        context.notices.post(Notice(symbolName: "bolt.fill", title: "Charging"))
        XCTAssertEqual(model.mode.kind, .notice)
        context.island.expand()
        XCTAssertEqual(model.mode.kind, .expanded)
        context.notices.dismiss()

        model.selectNeighbor(.previous)
        XCTAssertEqual(model.selectedModule?.descriptor.id, "a")
        model.selectNeighbor(.next)
        XCTAssertEqual(model.selectedModule?.descriptor.id, "b")
    }
}

@MainActor
final class ShellPreferencesTests: XCTestCase {
    func testRoundTripIncludingClearedShortcut() {
        let store = makeStore()
        let preferences = ShellPreferences(store: store) { _ in false }
        XCTAssertEqual(preferences.settings.shortcut?.displayString, "⌃⌥Space")
        preferences.settings.shortcut = nil
        preferences.settings.openTrigger = .click
        preferences.hasShownWelcome = true
        let restored = ShellPreferences(store: store)
        XCTAssertNil(restored.settings.shortcut)
        XCTAssertEqual(restored.settings.openTrigger, .click)
        XCTAssertTrue(restored.hasShownWelcome)
    }

    func testFirstRunAvoidsShortcutsTheSystemUses() {
        let store = makeStore()
        let first = ShellPreferences(store: store) { $0.displayString == "⌃⌥Space" }
        XCTAssertEqual(first.settings.shortcut?.displayString, "⌃⌥T")
        XCTAssertEqual(ShellPreferences(store: store) { _ in true }.settings.shortcut, first.settings.shortcut)
    }

    func testUnknownAndMissingValuesUseDefaults() throws {
        let data = Data(#"{"display":"hologram","hoverDelay":9,"showsMenuBarIcon":false}"#.utf8)
        let settings = try JSONDecoder().decode(ShellSettings.self, from: data)
        XCTAssertEqual(settings.display, .menuBar)
        XCTAssertEqual(settings.hoverDelay, 1)
        XCTAssertFalse(settings.showsMenuBarIcon)
        XCTAssertTrue(settings.hidesInFullScreen)
    }

    func testMenuEquivalent() {
        let shortcut = ShellSettings().shortcut?.menuEquivalent
        XCTAssertEqual(shortcut?.key, " ")
        XCTAssertEqual(shortcut?.modifiers, [.control, .option])
        XCTAssertNil(KeyCombo(keyCode: 96, modifiers: 0).menuEquivalent)
    }
}

@MainActor
final class LoginItemTests: XCTestCase {
    func testTurnsOnAndOff() {
        let item = LoginItem(service: FakeLoginItemService())
        XCTAssertFalse(item.isOn)
        item.setOn(true)
        XCTAssertEqual(item.status, .enabled)
        item.setOn(false)
        XCTAssertEqual(item.status, .disabled)
    }

    func testPendingApprovalIsNotAnError() {
        let service = FakeLoginItemService()
        service.statusAfterRegistering = .requiresApproval
        service.failsToRegister = true
        let item = LoginItem(service: service)
        item.setOn(true)
        XCTAssertTrue(item.isOn)
        XCTAssertNil(item.errorMessage)
    }

    func testFailureIsReported() {
        let service = FakeLoginItemService()
        service.statusAfterRegistering = .disabled
        service.failsToRegister = true
        let item = LoginItem(service: service)
        item.setOn(true)
        XCTAssertFalse(item.isOn)
        XCTAssertNotNil(item.errorMessage)
    }
}

final class FullScreenDetectorTests: XCTestCase {
    private let covering = [WindowSnapshot(layer: 0, bounds: CGRect(x: 0, y: 0, width: 1440, height: 900))]

    private func isFullScreen(
        _ windows: [WindowSnapshot], screen: ScreenInfo = .plain, autoHides: Bool = false, isActive: Bool = false
    ) -> Bool {
        FullScreenDetector(menuBarAutoHides: autoHides, isActiveAppFullScreen: isActive)
            .isFullScreen(screen, primaryHeight: screen.frame.height, windows: windows)
    }

    func testCoveringWindow() {
        XCTAssertTrue(isFullScreen(covering))
        XCTAssertFalse(isFullScreen([]))
        XCTAssertFalse(isFullScreen([WindowSnapshot(layer: 25, bounds: covering[0].bounds)]))
        XCTAssertFalse(isFullScreen([
            WindowSnapshot(layer: 0, bounds: CGRect(x: 0, y: 25, width: 1440, height: 875)),
        ]))
    }

    func testSplitView() {
        XCTAssertTrue(isFullScreen([
            WindowSnapshot(layer: 0, bounds: CGRect(x: 0, y: 0, width: 715, height: 900)),
        ]))
    }

    func testMaximizedWindowUnderHiddenMenuBar() {
        XCTAssertFalse(isFullScreen(covering, autoHides: true))
        XCTAssertTrue(isFullScreen(covering, autoHides: true, isActive: true))
    }

    func testNotchedFullScreenStartsBelowTheNotch() {
        let window = WindowSnapshot(layer: 0, bounds: CGRect(x: 0, y: 32, width: 1512, height: 950))
        XCTAssertTrue(isFullScreen([window], screen: .notched, isActive: true))
        XCTAssertFalse(isFullScreen([window], screen: .notched))
    }

    func testOtherDisplayIsIgnored() {
        var external = ScreenInfo.plain
        external.frame.origin.x = 1440
        XCTAssertFalse(isFullScreen(covering, screen: external))
    }
}

final class SwipeTrackerTests: XCTestCase {
    private var tracker = SwipeTracker()

    private func swipe(_ deltas: [CGVector]) -> [SwipeTracker.Direction] {
        let start = tracker.handle(.began, delta: .zero)
        let steps = deltas.map { tracker.handle(.changed, delta: $0) }
        return ([start] + steps + [tracker.handle(.ended, delta: .zero)]).compactMap(\.self)
    }

    func testOneStepPerGesture() {
        XCTAssertEqual(swipe(Array(repeating: CGVector(dx: -20, dy: 1), count: 10)), [.next])
        XCTAssertEqual(swipe(Array(repeating: CGVector(dx: 20, dy: 0), count: 3)), [.previous])
    }

    func testIgnoresShortAndDiagonalGestures() {
        XCTAssertEqual(swipe([CGVector(dx: 20, dy: 0)]), [])
        XCTAssertEqual(swipe(Array(repeating: CGVector(dx: 15, dy: 14), count: 10)), [])
    }

    func testIgnoresGesturesThatStartedElsewhere() {
        XCTAssertNil(tracker.handle(.changed, delta: CGVector(dx: 200, dy: 0)))
    }
}

@MainActor
final class WelcomeTests: XCTestCase {
    private let ids = Interest.allCases.reduce(into: Set<String>()) { $0.formUnion($1.featureIDs) }

    private func makeSettings() -> SettingsModel {
        let store = makeStore()
        return SettingsModel(
            registry: ModuleRegistry(modules: ids.sorted().map { FakeModule($0) }, store: store),
            preferences: ShellPreferences(store: store), loginItem: LoginItem(service: FakeLoginItemService()),
            updater: FakeUpdater()
        )
    }

    private func enabled(_ settings: SettingsModel) -> Set<String> {
        Set(settings.registry.enabled.map(\.descriptor.id))
    }

    func testANewInstallationStartsSmall() {
        let settings = makeSettings()
        _ = WelcomeModel(settings: settings, isFirstRun: true)
        XCTAssertEqual(enabled(settings), [
            "media", "controls", "keep-awake", "alerts", "quick-actions", "clipboard", "notes",
        ])
    }

    func testInterestsShareFeatures() {
        let settings = makeSettings()
        let welcome = WelcomeModel(settings: settings, isFirstRun: true)
        welcome.toggle(.files)
        XCTAssertTrue(enabled(settings).isSuperset(of: ["clipboard", "converter"]))
        welcome.toggle(.files)
        XCTAssertTrue(enabled(settings).contains("clipboard"), "Working faster still needs it")
        XCTAssertFalse(enabled(settings).contains("converter"))
        welcome.toggle(.everyday)
        welcome.toggle(.speed)
        welcome.move(by: 1)
        XCTAssertFalse(welcome.canContinue)
    }

    func testShowingTheGuideAgainChangesNothing() {
        let settings = makeSettings()
        settings.registry.setEnabled(false, id: "mirror")
        let before = enabled(settings)
        let welcome = WelcomeModel(settings: settings, isFirstRun: false)
        XCTAssertEqual(enabled(settings), before)
        XCTAssertEqual(welcome.interests, Set(Interest.allCases).subtracting([.calls]))
        welcome.move(by: -1)
        XCTAssertEqual(welcome.step, .greeting)
    }
}
