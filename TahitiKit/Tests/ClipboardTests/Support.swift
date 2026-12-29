import AppKit
@testable import Clipboard
import TahitiCore
import TahitiUI
import XCTest

@MainActor
final class FakePaste: PasteService {
    var isAllowed = false
    var requestCount = 0
    var pasteCount = 0

    func requestAccess() { requestCount += 1 }
    func paste() { pasteCount += 1 }
}

@MainActor
final class FakeShortcuts: ShortcutRegistering {
    var isAvailable = true
    var actions: [String: @MainActor () -> Void] = [:]

    func register(_: KeyCombo, id: String, action: @escaping @MainActor () -> Void) -> Bool {
        actions[id] = isAvailable ? action : nil
        return isAvailable
    }

    func unregister(id: String) { actions[id] = nil }
}

/// A module on a private pasteboard, temporary folder and throwaway preferences.
@MainActor
final class Harness {
    let pasteboard = NSPasteboard(name: .init("TahitiTests.\(UUID().uuidString)"))
    let paste = FakePaste()
    let shortcuts = FakeShortcuts()
    let directory = FileManager.default.temporaryDirectory.appending(path: "TahitiTests-\(UUID().uuidString)")
    let context: ModuleContext
    var frontmostApp: String? = "com.example.editor"
    private let suiteName = "TahitiTests.\(UUID().uuidString)"
    private(set) lazy var module = makeModule()

    init(settings: ClipboardSettings = ClipboardSettings()) throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        context = ModuleContext(
            preferences: PreferencesStore(defaults: defaults), notices: NoticeCenter(), hotKeys: HotKeyCenter(),
            island: IslandState(), storageDirectory: directory
        )
        context.preferences.save(settings, for: "clipboard.settings")
    }

    var store: ClipboardStore { module.store }
    var clipboardDirectory: URL { directory.appending(path: "Clipboard") }

    func start() async {
        module.activate()
        await store.waitUntilLoaded()
    }

    /// Simulates quitting and opening the app again.
    func relaunch() async {
        module.deactivate()
        module = makeModule()
        await start()
    }

    func stop() {
        module.deactivate()
        pasteboard.releaseGlobally()
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: directory)
    }

    func copy(_ entries: [String: Data]..., expecting count: Int? = nil) async throws {
        pasteboard.clearContents()
        pasteboard.writeObjects(entries.map { entry in
            let item = NSPasteboardItem()
            entry.forEach { item.setData($1, forType: .init($0)) }
            return item
        })
        store.checkPasteboard()
        if let count { try await waitUntil { self.store.items.count == count } } else { await settle() }
    }

    func copy(text: String, expecting count: Int? = nil) async throws {
        try await copy(["public.utf8-plain-text": Data(text.utf8)], expecting: count)
    }

    func settle() async {
        try? await Task.sleep(for: .milliseconds(60))
    }

    private func makeModule() -> ClipboardModule {
        ClipboardModule(context: context, dependencies: .init(
            pasteboard: pasteboard, frontmostApp: { [weak self] in self?.frontmostApp }, paste: paste,
            shortcuts: shortcuts, writeDelay: 0.02
        ))
    }
}

@MainActor
func waitUntil(_ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) async throws {
    for _ in 0 ..< 200 {
        if condition() { return }
        try await Task.sleep(for: .milliseconds(10))
    }
    XCTFail("Timed out", file: file, line: line)
}

func pngData(width: Int = 64, height: Int = 40, color: NSColor = .systemTeal) throws -> Data {
    let bitmap = try XCTUnwrap(NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSGradient(starting: color, ending: .systemIndigo)?.draw(
        in: NSRect(x: 0, y: 0, width: width, height: height),
        angle: 40
    )
    NSGraphicsContext.restoreGraphicsState()
    return try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
}
