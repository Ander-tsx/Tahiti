import AppKit
@testable import Clipboard
import SwiftUI
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
final class ClipboardTrayTests: XCTestCase {
    private func command(
        _ keyCode: UInt16, _ characters: String = "", modifiers: NSEvent.ModifierFlags = [], isRepeat: Bool = false,
        hasQuery: Bool = false, hasSelection: Bool = false
    ) throws -> ClipboardKeyCommand? {
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0, context: nil,
            characters: characters, charactersIgnoringModifiers: characters, isARepeat: isRepeat, keyCode: keyCode
        ))
        return ClipboardKeyCommand(event: event, hasQuery: hasQuery, hasSelection: hasSelection)
    }

    func testKeyMapping() throws {
        XCTAssertEqual(try command(124), .next)
        XCTAssertNil(try command(124, modifiers: .option))
        XCTAssertEqual(try command(36), .use(asPlainText: false))
        XCTAssertEqual(try command(36, modifiers: .shift), .use(asPlainText: true))
        XCTAssertEqual(try command(51), .delete)
        XCTAssertNil(try command(51, hasQuery: true))
        XCTAssertNil(try command(51, isRepeat: true))
        XCTAssertEqual(try command(20, "3", modifiers: .command), .useNumber(3))
        XCTAssertNil(try command(20, "3"))
        XCTAssertNil(try command(0, "a"))
    }

    func testSidewaysArrowsMoveTheCursorWhileSearching() throws {
        XCTAssertNil(try command(123, hasQuery: true))
        XCTAssertNil(try command(124, hasQuery: true))
        XCTAssertEqual(try command(125, hasQuery: true), .next)
        XCTAssertEqual(try command(123, hasQuery: true, hasSelection: true), .previous)
    }

    func testNavigationSearchAndDeletion() async throws {
        let harness = try Harness()
        defer { harness.stop() }
        await harness.start()
        for (index, text) in ["apple", "banana", "https://example.com"].enumerated() {
            try await harness.copy(text: text, expecting: index + 1)
        }
        let model = ClipboardTrayModel(store: harness.store)
        XCTAssertFalse(model.handle(.delete))
        XCTAssertEqual(harness.store.items.count, 3)

        _ = model.handle(.next)
        _ = model.handle(.next)
        XCTAssertEqual(model.selectedID, harness.store.items[1].id)
        XCTAssertTrue(model.handle(.delete))
        XCTAssertEqual(harness.store.items.map(\.text), ["https://example.com", "apple"])
        XCTAssertEqual(model.selectedID, harness.store.items[1].id)

        model.filter = .links
        XCTAssertEqual(model.visibleItems.map(\.text), ["https://example.com"])
        model.filter = .all
        model.query = "APP"
        XCTAssertNil(model.selectedID)
        XCTAssertTrue(model.handle(.use(asPlainText: false)))
        try await waitUntil { harness.pasteboard.string(forType: .string) == "apple" }
    }

    func testImagesDragAsFileAndData() throws {
        let image = try ClipboardPayload(entries: [[.init(type: "public.png", data: pngData())]])
        let writer = try XCTUnwrap(ClipboardDragView.writers(for: image).first as? ImageFilePromise)
        let pasteboard = NSPasteboard(name: .init("TahitiTests.\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        XCTAssertTrue(writer.writableTypes(for: pasteboard).contains(.png))
        XCTAssertGreaterThan(writer.writableTypes(for: pasteboard).count, 1)
        XCTAssertEqual(writer.pasteboardPropertyList(forType: .png) as? Data, image.entries[0][0].data)

        let files = ClipboardPayload(entries: ["a", "b"].map {
            [.init(type: ClipboardTypes.fileURL, data: Data("file:///tmp/\($0)".utf8))]
        })
        XCTAssertEqual(ClipboardDragView.writers(for: files).count, 2)
    }

    func testClickingACardUsesItAndRightClickOffersAMenu() async throws {
        let harness = try Harness()
        defer { harness.stop() }
        await harness.start()
        try await harness.copy(text: "first", expecting: 1)
        try await harness.copy(text: "second", expecting: 2)
        let hosting = NSHostingView(
            rootView: harness.module.makeContentView().frame(
                width: IslandMetrics.contentSize.width, height: IslandMetrics.contentSize.height
            )
        )
        hosting.frame = CGRect(origin: .zero, size: IslandMetrics.contentSize)
        let window = NSWindow(contentRect: hosting.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        await harness.settle()

        let secondCard = CGPoint(x: ClipboardCard.size.width * 1.5 + 10, y: 60)
        func event(_ type: NSEvent.EventType) throws -> NSEvent {
            try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: secondCard, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            ))
        }
        let target = try XCTUnwrap(hosting.hitTest(secondCard) as? ClipboardDragView)
        try XCTAssertNotNil(hosting.menu(for: event(.rightMouseDown)))
        try target.mouseDown(with: event(.leftMouseDown))
        try target.mouseUp(with: event(.leftMouseUp))
        try await waitUntil { harness.pasteboard.string(forType: .string) == "first" }
    }

    func testFiltersRespondUpToTheirEdges() async throws {
        let harness = try Harness()
        defer { harness.stop() }
        await harness.start()
        let model = ClipboardTrayModel(store: harness.store)
        let size = IslandMetrics.contentSize
        let hosting = NSHostingView(
            rootView: ClipboardTrayView(store: harness.store, artwork: harness.module.artwork, model: model)
                .frame(width: size.width, height: size.height)
        )
        hosting.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: hosting.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        await harness.settle()

        let barMinX: CGFloat = 240
        for (index, filter) in ClipboardFilter.allCases.enumerated().reversed() {
            let point = CGPoint(x: barMinX + CGFloat(index) * 36 + 3, y: size.height - 3)
            func event(_ type: NSEvent.EventType) throws -> NSEvent {
                try XCTUnwrap(NSEvent.mouseEvent(
                    with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
                ))
            }
            let target = try XCTUnwrap(hosting.hitTest(point))
            try target.mouseDown(with: event(.leftMouseDown))
            try target.mouseUp(with: event(.leftMouseUp))
            try await waitUntil { model.filter == filter }
        }
    }

    func testSnapshots() async throws {
        let harness = try Harness()
        defer { harness.stop() }
        harness.frontmostApp = "com.apple.Terminal"
        await harness.start()
        try render(harness, "clipboard-empty")
        try await fill(harness)
        for item in harness.store.items { _ = await harness.module.artwork.thumbnail(for: item.id) }
        try render(harness, "clipboard-items")
        try snapshotFitted(harness.module, name: "clipboard")
        try snapshotWidgets(harness.module, name: "clipboard")

        let model = ClipboardTrayModel(store: harness.store)
        _ = model.handle(.next)
        _ = model.handle(.next)
        try render(harness, "clipboard-selected", model: model)
        model.query = "zzz"
        try render(harness, "clipboard-no-matches", model: model)
        harness.store.settings.isPaused = true
        harness.store.clear(includingPinned: true)
        try render(harness, "clipboard-paused")
        for scheme in [ColorScheme.dark, .light] {
            let settings = ClipboardSettingsView(store: harness.store).environment(\.colorScheme, scheme)
            try snapshot(
                settings, size: CGSize(width: 520, height: 1040), name: "clipboard-settings-\(scheme)",
                background: Color(nsColor: .windowBackgroundColor)
            )
        }
    }

    private func fill(_ harness: Harness) async throws {
        try await harness.copy(
            [ClipboardTypes.fileURL: Data("file:///System/Applications/Calculator.app".utf8)],
            [ClipboardTypes.fileURL: Data("file:///System/Applications".utf8)],
            expecting: 1
        )
        try await harness.copy(text: "#40D6C9", expecting: 2)
        try await harness.copy(["public.png": pngData(width: 640, height: 400)], expecting: 3)
        try await harness.copy(text: "https://www.apple.com/macos/sonoma/", expecting: 4)
        try await harness.copy(
            text: "The lagoon was calm that morning, and the whole island seemed to be holding its breath.",
            expecting: 5
        )
        harness.store.togglePin(harness.store.items[1])
    }

    private func render(_ harness: Harness, _ name: String, model: ClipboardTrayModel? = nil) throws {
        try snapshot(
            ClipboardTrayView(store: harness.store, artwork: harness.module.artwork, model: model),
            size: IslandMetrics.contentSize, name: name
        )
    }
}
