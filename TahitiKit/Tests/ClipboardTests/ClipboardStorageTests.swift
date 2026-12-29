@testable import Clipboard
import XCTest

final class ClipboardStorageTests: XCTestCase {
    private var directory = URL(filePath: "/")

    override func setUp() {
        directory = FileManager.default.temporaryDirectory.appending(path: "TahitiStorage-\(UUID().uuidString)")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
    }

    private func write(_ texts: [String]) async throws -> [ClipboardItem] {
        let storage = ClipboardStorage(directory: directory, delay: 60)
        _ = await storage.load(isPersistent: true)
        var items: [ClipboardItem] = []
        for text in texts {
            let payload = ClipboardPayload.plainText(text)
            let item = try XCTUnwrap(ClipboardAnalyzer.item(for: payload, source: nil, date: .now))
            items.insert(item, at: 0)
            storage.update(items, adding: payload, for: item.id)
        }
        storage.close()
        return items
    }

    private func permissions(_ url: URL) throws -> Int? {
        try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
    }

    private func files() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
    }

    func testRoundTripWithPrivateFiles() async throws {
        let items = try await write(["one", "two"])
        let storage = ClipboardStorage(directory: directory)
        let result = await storage.load(isPersistent: true)
        XCTAssertEqual(result.items.map(\.text), ["two", "one"])
        XCTAssertFalse(result.wasRepaired)
        let payload = await storage.payload(for: items[0].id)
        XCTAssertEqual(payload, .plainText("two"))

        XCTAssertEqual(try permissions(directory), 0o700)
        XCTAssertEqual(try files().count, 3)
        for file in try files() { XCTAssertEqual(try permissions(file), 0o600) }
        XCTAssertEqual(try directory.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
    }

    func testDamagedIndexIsRebuiltFromContents() async throws {
        _ = try await write(["one", "two"])
        try Data("{broken".utf8).write(to: directory.appending(path: "index.json"))
        let storage = ClipboardStorage(directory: directory)
        let result = await storage.load(isPersistent: true)
        XCTAssertTrue(result.wasRepaired)
        XCTAssertEqual(Set(result.items.map(\.text)), ["one", "two"])
        storage.close()
        let reloaded = await ClipboardStorage(directory: directory).load(isPersistent: true)
        XCTAssertFalse(reloaded.wasRepaired)
        XCTAssertEqual(reloaded.items.count, 2)
    }

    func testDamagedPayloadOnlyLosesThatItem() async throws {
        let items = try await write(["one", "two"])
        try Data("x".utf8).write(to: directory.appending(path: "\(items[0].id.uuidString).clip"))
        let storage = ClipboardStorage(directory: directory)
        _ = await storage.load(isPersistent: true)
        let damaged = await storage.payload(for: items[0].id)
        let intact = await storage.payload(for: items[1].id)
        XCTAssertNil(damaged)
        XCTAssertNotNil(intact)
    }

    func testRemovedItemsAreDeletedFromDisk() async throws {
        let items = try await write(["one", "two"])
        let storage = ClipboardStorage(directory: directory, delay: 60)
        _ = await storage.load(isPersistent: true)
        storage.update([items[1]])
        storage.close()
        XCTAssertEqual(try files().filter { $0.pathExtension == "clip" }.count, 1)
    }

    func testTurningPersistenceOffErasesFilesButKeepsContents() async throws {
        let items = try await write(["one"])
        let storage = ClipboardStorage(directory: directory, delay: 0)
        _ = await storage.load(isPersistent: true)
        storage.setPersistent(false)
        let payload = await storage.payload(for: items[0].id)
        XCTAssertEqual(payload, .plainText("one"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
        storage.setPersistent(true)
        storage.close()
        XCTAssertEqual(try files().count, 2)
    }

    func testWriteFailureIsReportedAndContentsSurvive() async throws {
        try Data().write(to: directory)
        let failed = expectation(description: "failure reported")
        let storage = ClipboardStorage(directory: directory, delay: 0)
        _ = await storage.load(isPersistent: true) { if !$0 { failed.fulfill() } }
        let payload = ClipboardPayload.plainText("one")
        let item = try XCTUnwrap(ClipboardAnalyzer.item(for: payload, source: nil, date: .now))
        storage.update([item], adding: payload, for: item.id)
        await fulfillment(of: [failed], timeout: 2)
        let kept = await storage.payload(for: item.id)
        XCTAssertEqual(kept, payload)
    }
}
