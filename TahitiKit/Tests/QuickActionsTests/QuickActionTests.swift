@testable import QuickActions
import TahitiUI
import XCTest

@MainActor
final class QuickActionTests: XCTestCase {
    func testDefaultsExistOnThisMac() {
        for action in QuickAction.defaults {
            if let file = action.target.file { XCTAssertNotNil(file.resolved(), file.path) }
        }
        XCTAssertTrue(ScreenLock.isAvailable)
    }

    func testSystemStepsPointAtInstalledTools() {
        for action in SystemAction.allCases {
            switch action.step {
            case let .openApplication(url), let .open(url):
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), url.path)
            case let .run(command):
                XCTAssertTrue(FileManager.default.isExecutableFile(atPath: command.executable))
            case .lockScreen: break
            }
        }
    }

    func testUserTextIsPassedAsOneArgument() {
        XCTAssertEqual(
            ActionTarget.shortcut(name: "-x; rm").step,
            .run(Command(executable: "/usr/bin/shortcuts", arguments: ["run", "--", "-x; rm"], timeout: nil))
        )
        XCTAssertEqual(
            ActionTarget.command(ShellCommand(script: "echo \"$HOME\"", timeout: 60)).step,
            .run(Command(executable: "/bin/zsh", arguments: ["-lc", "echo \"$HOME\""], timeout: 60))
        )
    }

    func testAddressValidation() {
        XCTAssertEqual(ActionDraft.url(from: " example.com/a ")?.absoluteString, "https://example.com/a")
        XCTAssertEqual(ActionDraft.url(from: "localhost:3000")?.absoluteString, "https://localhost:3000")
        XCTAssertEqual(ActionDraft.url(from: "mailto:a@b.co")?.absoluteString, "mailto:a@b.co")
        XCTAssertEqual(ActionDraft.url(from: "things://add")?.absoluteString, "things://add")
        for invalid in ["", "hello", "two words.com", "file:///etc", "https://"] {
            XCTAssertNil(ActionDraft.url(from: invalid), invalid)
        }
    }

    func testDraftProblemsAndRoundTrip() throws {
        var draft = ActionDraft(kind: .command)
        XCTAssertEqual(draft.problem, .missingScript)
        XCTAssertNil(draft.action)
        draft.command.script = "ls"
        draft.name = "  "
        XCTAssertNil(try XCTUnwrap(draft.action).customName)
        draft.name = "List"
        draft.symbolName = "not.a.symbol"
        XCTAssertEqual(draft.problem, .unknownSymbol)
        draft.symbolName = "star.fill"
        let action = try XCTUnwrap(draft.action)
        XCTAssertEqual(ActionDraft(action: action).action, action)
    }

    func testUnreadableEntriesAreSkipped() throws {
        let data = try JSONEncoder().encode(StoredActions(actions: Array(QuickAction.defaults.prefix(2))))
        var list = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [Any])
        list.insert(["id": "future"], at: 1)
        let decoded = try JSONDecoder().decode(StoredActions.self, from: JSONSerialization.data(withJSONObject: list))
        XCTAssertEqual(decoded.actions.map(\.title), QuickAction.defaults.prefix(2).map(\.title))
    }

    func testMovedFilesAreFoundAndDeletedOnesAreNot() throws {
        let harness = try Harness()
        defer { harness.stop() }
        let original = try harness.makeFile("a.txt")
        let reference = FileReference(url: original)
        let moved = harness.directory.appending(path: "b.txt")
        try FileManager.default.moveItem(at: original, to: moved)
        XCTAssertEqual(reference.resolved()?.url.lastPathComponent, "b.txt")

        let trash = harness.directory.appending(path: ".Trash")
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: moved, to: trash.appending(path: "b.txt"))
        XCTAssertNil(reference.resolved())
    }
}
