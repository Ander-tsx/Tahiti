import AppKit
import SwiftUI
import TahitiCore
import TahitiTestSupport
import TahitiUI
@testable import Teleprompter
import XCTest

@MainActor
final class TeleprompterTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "Teleprompter-\(UUID().uuidString)")
    private lazy var context = ModuleContext(
        preferences: PreferencesStore(defaults: MemoryDefaults()), notices: NoticeCenter(), hotKeys: HotKeyCenter(),
        island: IslandState(), storageDirectory: folder
    )

    override func setUp() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func makeController() -> TeleprompterController {
        let controller = TeleprompterController(
            context: context, countdownStep: .milliseconds(5), saveDelay: .milliseconds(5)
        )
        controller.activate()
        return controller
    }

    private func eventually(_ message: String, _ condition: () -> Bool) async throws {
        for _ in 0 ..< 400 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTFail("Timed out: \(message)")
    }

    func testScriptFacts() {
        let script = Script(text: "\n  Hello, sea \nIt’s a good-looking day")
        XCTAssertEqual(script.title, "Hello, sea")
        XCTAssertEqual(script.wordCount, 7)
        XCTAssertEqual(script.readingTime(wordsPerMinute: 70), 6, accuracy: 0.001)
        XCTAssertNil(Script(text: " \n ").title)
    }

    func testScriptsSurviveARestart() {
        let controller = makeController()
        controller.addScript("First")
        controller.addScript()
        controller.edit("Second")
        controller.deactivate()
        let restored = makeController()
        XCTAssertEqual(restored.scripts.map(\.text), ["Second", "First"])
        XCTAssertEqual(restored.selected?.text, "Second")
        restored.delete(restored.scripts[0].id)
        XCTAssertEqual(restored.selected?.text, "First")
    }

    func testOpensDocuments() throws {
        let controller = makeController()
        let word = folder.appending(path: "Talk.docx")
        let text = NSAttributedString(string: "Buenos días a todos")
        try text.data(
            from: NSRange(location: 0, length: text.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.officeOpenXML]
        ).write(to: word)
        controller.open(word)
        XCTAssertEqual(controller.selected?.text, "Buenos días a todos")
        controller.open(folder.appending(path: "missing.txt"))
        XCTAssertEqual(controller.scripts.count, 1)
        XCTAssertNotNil(context.notices.current)
    }

    func testReadingHoldsTheIslandOpen() async throws {
        let controller = makeController()
        controller.start()
        XCTAssertEqual(controller.phase, .editing, "An empty teleprompter cannot start")
        controller.addScript("One two three")
        context.island.expand(moduleID: "teleprompter")
        controller.start()
        XCTAssertEqual(controller.phase, .countdown(3))
        XCTAssertTrue(context.island.isPinned && context.island.ignoresOutsideClicks)
        try await eventually("countdown ends") { controller.isRunning }
        controller.moved(to: 0.5)
        controller.toggle()
        XCTAssertEqual(controller.phase, .paused)
        XCTAssertFalse(context.island.isPinned || context.island.ignoresOutsideClicks)
        controller.toggle()
        controller.moved(to: 1)
        XCTAssertEqual(controller.phase, .paused)
        let restarts = controller.restartCount
        controller.toggle()
        XCTAssertEqual(controller.restartCount, restarts + 1)
        XCTAssertEqual(controller.progress, 0)
        controller.stop()
        XCTAssertEqual(controller.phase, .editing)
    }

    func testSettingsStayInRange() {
        let controller = makeController()
        controller.changeSpeed(by: 100)
        XCTAssertEqual(controller.settings.speed, 260)
        controller.changeSpeed(by: -100)
        XCTAssertEqual(controller.settings.speed, 60)
        controller.changeFontSize(by: 100)
        XCTAssertEqual(controller.settings.fontSize, 48)
    }

    func testTextScrollsAtTheChosenPace() {
        let view = PrompterScrollView()
        view.frame = CGRect(x: 0, y: 0, width: 500, height: 180)
        var progress: [Double] = []
        view.onMove = { progress.append($0) }
        view.show((1 ... 60).map { "Line number \($0) of a long script" }.joined(separator: "\n"), fontSize: 28)
        view.duration = 10
        view.layoutSubtreeIfNeeded()
        view.restart(count: 1)
        let start = view.contentView.bounds.minY
        for _ in 0 ..< 300 { view.advance(by: 1.0 / 60) }
        XCTAssertEqual(progress.last ?? 0, 0.5, accuracy: 0.01)
        XCTAssertEqual(view.contentView.bounds.minY - start, view.travel / 2, accuracy: 3)
        view.show(String(repeating: "word ", count: 400), fontSize: 40)
        for _ in 0 ..< 400 { view.advance(by: 1.0 / 60) }
        XCTAssertEqual(progress.last, 1)
        XCTAssertGreaterThan(progress.count, 50)
    }

    func testSnapshots() throws {
        let controller = makeController()
        func render(_ name: String) throws {
            let view = TeleprompterView(controller: controller)
            try snapshot(view, size: IslandMetrics.contentSize, name: "teleprompter-\(name)")
        }
        try render("empty")
        controller.addScript("Closing remarks")
        controller.addScript(
            "Good morning, everyone.\nToday I want to show you something we have been building for months. It is "
                + "small, it is quiet, and it sits right where you are already looking.\nLet’s begin with the problem."
        )
        try render("editor")
        try snapshotFitted(TeleprompterModule(controller: controller), name: "teleprompter")
        try snapshotWidgets(TeleprompterModule(controller: controller), name: "teleprompter")
        controller.settings.countsDown = false
        controller.start()
        controller.pause()
        try render("paused")
        controller.toggle()
        try render("running")
        try snapshot(
            TeleprompterSettingsView(controller: controller), size: CGSize(width: 520, height: 420),
            name: "teleprompter-settings", background: Color(white: 0.15)
        )
    }
}
