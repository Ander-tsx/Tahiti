@testable import QuickActions
import TahitiUI
import XCTest

@MainActor
final class QuickActionsStoreTests: XCTestCase {
    private let combo = KeyCombo(keyCode: 1, modifiers: 256)
    private let website = QuickAction(target: .website(URL(filePath: "/x")), customName: "Site")
    private let command = QuickAction(target: .command(ShellCommand(script: "true")), customName: "Build")

    func testFirstRunThenPersistence() throws {
        let harness = try Harness()
        defer { harness.stop() }
        let store = harness.makeStore()
        XCTAssertEqual(store.actions.map(\.title), QuickAction.defaults.map(\.title))
        store.actions.forEach { store.delete($0.id) }
        XCTAssertTrue(harness.makeStore().actions.isEmpty)
    }

    func testReordering() throws {
        let harness = try Harness()
        defer { harness.stop() }
        let store = harness.makeStore()
        let ids = store.actions.map(\.id)
        store.move(ids[0], to: ids[2])
        XCTAssertEqual(store.actions.prefix(3).map(\.id), [ids[1], ids[2], ids[0]])
        store.move(ids[0], by: -2)
        XCTAssertEqual(store.actions.map(\.id), ids)
        store.move(ids[0], by: -1)
        XCTAssertEqual(harness.makeStore().actions.map(\.id), ids)
    }

    func testDroppedItemsAreAddedOnce() throws {
        let harness = try Harness()
        defer { harness.stop() }
        let store = harness.makeStore([])
        let app = URL(filePath: "/System/Applications/Calculator.app")
        let site = try XCTUnwrap(URL(string: "https://www.example.com/a"))
        store.add([app, site])
        store.add([app])
        XCTAssertEqual(store.actions.map(\.target.kind), [.application, .website])
        XCTAssertEqual(store.actions.last?.title, "example.com")
    }

    func testCommandOutcomesBecomeNotices() async throws {
        let harness = try Harness()
        defer { harness.stop() }
        let store = harness.makeStore([command])
        let cases: [(CommandResult, String)] = [
            (.init(ending: .exited(0), output: "ok\n"), "Build"),
            (.init(ending: .exited(2), output: "bad\n"), "Build failed"),
            (.init(ending: .timedOut(30), output: ""), "Build was stopped"),
        ]
        for (result, title) in cases {
            harness.system.result = result
            store.run(command)
            await store.waitUntilFinished(command.id)
            XCTAssertEqual(harness.context.notices.current?.title, title)
            harness.context.notices.dismiss()
        }
        XCTAssertTrue(store.runningIDs.isEmpty)
    }

    func testDeniedAutomationExplainsWhatToAllow() async throws {
        let harness = try Harness()
        defer { harness.stop() }
        let action = QuickAction(target: .system(.toggleDarkMode))
        let store = harness.makeStore([action])
        harness.system.result = .init(ending: .exited(1), output: "execution error: Not authorized. (-1743)")
        store.run(action)
        await store.waitUntilFinished(action.id)
        XCTAssertEqual(harness.context.notices.current?.detail?.contains("System Events"), true)
    }

    func testRunningTwiceStartsOnceAndStopIsSilent() async throws {
        let harness = try Harness()
        defer { harness.stop() }
        harness.system.delay = .seconds(20)
        let store = harness.makeStore([command])
        store.run(command)
        store.run(command)
        XCTAssertEqual(store.runningIDs, [command.id])
        await Task.yield()
        store.stop(command.id)
        await store.waitUntilFinished(command.id)
        XCTAssertLessThanOrEqual(harness.system.steps.count, 1)
        XCTAssertNil(harness.context.notices.current)
        XCTAssertTrue(store.runningIDs.isEmpty)
    }

    func testEmptyTrashNeedsConfirmation() async throws {
        let harness = try Harness()
        defer { harness.stop() }
        var action = QuickAction(target: .system(.emptyTrash))
        action.shortcut = combo
        let store = harness.makeStore([action])
        harness.shortcuts.registered.values.first?.action()
        XCTAssertEqual(store.confirmation, action)
        XCTAssertTrue(harness.context.island.isExpanded)
        XCTAssertTrue(harness.context.island.isPinned)
        store.gridDisappeared()
        XCTAssertEqual(store.confirmation, action)
        harness.context.island.selectedModuleID = "other"
        store.gridDisappeared()
        XCTAssertNil(store.confirmation)
        XCTAssertFalse(harness.context.island.isPinned)
        store.confirm()
        XCTAssertTrue(harness.system.steps.isEmpty)

        store.run(action)
        store.confirm()
        await store.waitUntilFinished(action.id)
        XCTAssertEqual(harness.system.steps, [SystemAction.emptyTrash.step])
    }

    func testMissingFileIsReportedAndMovedFileIsFollowed() async throws {
        let harness = try Harness()
        defer { harness.stop() }
        let gone = try harness.makeFile("gone.txt")
        let moving = try harness.makeFile("moving.txt")
        let actions = [gone, moving].map { QuickAction(target: ActionTarget(url: $0)) }
        let store = harness.makeStore(actions)
        try FileManager.default.removeItem(at: gone)
        try FileManager.default.moveItem(at: moving, to: harness.directory.appending(path: "moved.txt"))

        await store.refreshFiles()
        XCTAssertEqual(store.missingIDs, [actions[0].id])
        XCTAssertEqual(store.actions[1].target.file?.url.lastPathComponent, "moved.txt")
        store.run(actions[0])
        await store.waitUntilFinished(actions[0].id)
        XCTAssertTrue(harness.system.steps.isEmpty)
        XCTAssertNotNil(harness.context.notices.current)
    }

    func testMissingFileLeadsToSettingsUntilItIsBack() async throws {
        let harness = try Harness()
        defer { harness.stop() }
        let file = try harness.makeFile("report.txt")
        let action = QuickAction(target: ActionTarget(url: file))
        let store = harness.makeStore([action])
        var openedPages: [String?] = []
        harness.context.island.openSettings = { openedPages.append($0) }

        try FileManager.default.removeItem(at: file)
        await store.runIfFound(action)
        XCTAssertEqual(openedPages, ["quick-actions"])
        XCTAssertTrue(harness.system.steps.isEmpty)

        _ = try harness.makeFile("report.txt")
        await store.runIfFound(action)
        await store.waitUntilFinished(action.id)
        XCTAssertEqual(openedPages.count, 1)
        XCTAssertEqual(harness.system.steps, [.open(file.standardizedFileURL)])
    }

    func testShortcutConflicts() throws {
        let harness = try Harness()
        defer { harness.stop() }
        let store = harness.makeStore([website, command])
        var first = website
        first.shortcut = combo
        XCTAssertNil(store.save(first))
        XCTAssertNil(store.save(first))
        var second = command
        second.shortcut = combo
        XCTAssertEqual(store.save(second), .shortcutUsed(owner: "Site"))

        let taken = KeyCombo(keyCode: 2, modifiers: 256)
        harness.shortcuts.reserved = [taken]
        second.shortcut = taken
        XCTAssertEqual(store.save(second), .shortcutUnavailable)
        XCTAssertNil(store.actions[1].shortcut)
        XCTAssertEqual(harness.shortcuts.registered.count, 1)
    }

    func testShortcutsAreReleasedAfterDeactivation() throws {
        let harness = try Harness()
        defer { harness.stop() }
        var action = website
        action.shortcut = combo
        let store = harness.makeStore([action])
        XCTAssertEqual(harness.shortcuts.registered.count, 1)
        store.deactivate()
        XCTAssertTrue(harness.shortcuts.registered.isEmpty)
        harness.shortcuts.reserved = [combo]
        store.activate()
        XCTAssertEqual(store.unavailableShortcutIDs, [action.id])
    }

    func testShortcutLibrary() async throws {
        let harness = try Harness()
        defer { harness.stop() }
        harness.system.result = .init(ending: .exited(0), output: "Zip\nAlbum 10\nAlbum 2\n")
        let names = await ShortcutLibrary(system: harness.system).names()
        XCTAssertEqual(names, ["Album 2", "Album 10", "Zip"])
        harness.system.result = .init(ending: .exited(1), output: "")
        let failure = await ShortcutLibrary(system: harness.system).names()
        XCTAssertNil(failure)
    }
}
