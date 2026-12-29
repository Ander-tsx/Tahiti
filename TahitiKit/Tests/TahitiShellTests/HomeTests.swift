import SwiftUI
import TahitiCore
@testable import TahitiShell
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
final class HomeTests: XCTestCase {
    private let store = makeStore()
    private lazy var context = makeContext(store: store)
    private let features = ["media", "keep-awake", "alerts", "quick-actions", "notes", "plain"].map { id in
        let module = FakeModule(id)
        module.widgetSizes = id == "plain" ? [] : id == "media" ? [.large, .small] : [.small, .medium]
        return module
    }

    private func makeHome() -> HomeModule { HomeModule(context: context, features: features) }

    private func makeModel(_ home: HomeModule, _ screen: ScreenInfo = .plain) -> IslandModel {
        let registry = ModuleRegistry(modules: [home] + features, store: store)
        home.isFeatureOn = { registry.isEnabled($0) }
        return IslandModel(registry: registry, context: context, geometry: IslandGeometry(screen: screen))
    }

    func testPackingFillsTheGaps() {
        let packing = WidgetPacking([.large, .small, .medium, .small, .tall])
        XCTAssertEqual(packing.origins.map(\.column), [0, 2, 2, 3, 0])
        XCTAssertEqual(packing.origins.map(\.row), [0, 0, 1, 0, 2])
        XCTAssertEqual(packing.rows, 4)
        XCTAssertEqual(WidgetPacking([]).height, 0)
        XCTAssertEqual(WidgetPacking([.large]).height, IslandMetrics.contentSize.height)
        XCTAssertEqual(4 * WidgetSize.cell.width + 3 * IslandMetrics.spacing, IslandMetrics.contentSize.width)
    }

    func testStartsWithASuggestionOfTheFeaturesThatAreOn() {
        let home = makeHome()
        XCTAssertEqual(home.widgets.map(\.id), ["media", "keep-awake", "alerts", "quick-actions"])
        XCTAssertEqual(home.contentHeight, IslandMetrics.contentSize.height)
        home.isFeatureOn = { $0 != "alerts" }
        XCTAssertEqual(home.widgets.map(\.id), ["media", "keep-awake", "quick-actions"])
        XCTAssertEqual(home.available.map(\.id), ["notes"])
        home.isFeatureOn = { _ in true }
        XCTAssertEqual(home.widgets.count, 4, "A feature that returns brings its widget back")
    }

    func testEditingIsSaved() {
        let home = makeHome()
        home.add("notes")
        home.add("notes")
        home.add("plain")
        home.move("notes", to: "media")
        home.resize("media", to: .small)
        home.remove("alerts")
        let restored = makeHome()
        XCTAssertEqual(restored.widgets.map(\.id), ["notes", "media", "keep-awake", "quick-actions"])
        XCTAssertEqual(restored.widgets[1].size, .small)
        restored.move("media", by: -1)
        restored.move("media", by: -1)
        XCTAssertEqual(restored.widgets.first?.id, "media")
        restored.resize(restored.widgets[0])
        XCTAssertEqual(restored.widgets[0].size, .large)
        restored.resize("media", to: .tall)
        XCTAssertEqual(restored.widgets[0].size, .large, "Unsupported sizes fall back to the suggested one")
        restored.restoreSuggested()
        XCTAssertEqual(restored.widgets.map(\.id), ["media", "keep-awake", "alerts", "quick-actions"])
    }

    func testEditingHoldsTheIslandOpen() {
        let home = makeHome()
        let height = home.contentHeight
        home.startEditing()
        XCTAssertTrue(context.island.isExpanded && context.island.isPinned)
        XCTAssertGreaterThan(home.contentHeight, height)
        home.viewDisappeared()
        XCTAssertTrue(home.isEditing, "Another view of Home is on screen")
        context.island.collapse()
        home.viewDisappeared()
        XCTAssertFalse(home.isEditing || context.island.isPinned)
    }

    func testTheIslandOpensOnHomeUnlessAskedOtherwise() {
        let island = IslandState()
        island.landingModuleID = { HomeModule.id }
        island.expand(moduleID: "notes")
        XCTAssertEqual(island.selectedModuleID, "notes")
        island.expand()
        XCTAssertEqual(island.selectedModuleID, "notes", "Already open")
        island.collapse()
        island.expand()
        XCTAssertEqual(island.selectedModuleID, HomeModule.id)
        island.landingModuleID = { nil }
        island.selectedModuleID = "notes"
        island.collapse()
        island.expand()
        XCTAssertEqual(island.selectedModuleID, "notes")
    }

    func testTheBarShowsAFewTabsAndTheOpenOne() {
        let model = makeModel(makeHome())
        model.tabLimit = 3
        XCTAssertEqual(model.tabs.map(\.id), ["home", "media", "keep-awake"])
        XCTAssertTrue(model.hasMoreFeatures)
        model.select("notes")
        XCTAssertEqual(model.tabs.map(\.id), ["home", "media", "keep-awake", "notes"])
        model.select(FeatureLauncher.id)
        XCTAssertTrue(model.showsAllFeatures)
        XCTAssertNil(model.selectedModule)
        XCTAssertEqual(model.tabs.count, 3)
        XCTAssertEqual(model.launcherFeatures.count, 6)
        XCTAssertEqual(model.contentHeight, FeatureLauncher.height(count: 6))
        model.tabLimit = 7
        XCTAssertFalse(model.hasMoreFeatures || model.showsAllFeatures)
        XCTAssertEqual(model.selectedModule?.descriptor.id, "home")
    }

    func testSnapshots() throws {
        try XCTSkipIf(ProcessInfo.processInfo.environment["TAHITI_SNAPSHOTS"] == nil)
        for (screen, name) in [(ScreenInfo.plain, "pill"), (.notched, "housing")] {
            let home = makeHome()
            let model = makeModel(home, screen)
            func render(_ state: String) throws {
                let view = IslandRootView(model: model).background(Color(white: 0.6))
                try snapshot(view, size: model.geometry.windowFrame.size, name: "home-\(name)-\(state)")
            }
            context.island.expand(moduleID: HomeModule.id)
            try render("widgets")
            home.startEditing()
            try render("editing")
            home.stopEditing()
            model.select(FeatureLauncher.id)
            try render("launcher")
            model.select("notes")
            try render("feature")
            model.select(HomeModule.id)
            home.widgets.forEach { home.remove($0.id) }
            try render("empty")
            home.restoreSuggested()
        }
        try snapshot(
            HomeSettingsView(home: makeHome()), size: CGSize(width: 520, height: 300), name: "home-settings",
            background: Color(white: 0.15)
        )
    }
}
