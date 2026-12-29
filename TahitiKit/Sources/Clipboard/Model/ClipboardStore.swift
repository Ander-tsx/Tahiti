import AppKit
import Observation
import TahitiUI

@MainActor
protocol ShortcutRegistering {
    func register(_ combo: KeyCombo, id: String, action: @escaping @MainActor () -> Void) -> Bool
    func unregister(id: String)
}

extension HotKeyCenter: ShortcutRegistering {}

/// Coordinates capture, history, storage and copying back.
@MainActor
@Observable
final class ClipboardStore {
    struct Dependencies {
        var pasteboard: NSPasteboard = .general
        var frontmostApp: () -> String? = { NSWorkspace.shared.frontmostApplication?.bundleIdentifier }
        var paste: any PasteService = SystemPasteService()
        var shortcuts: any ShortcutRegistering
        var writeDelay: TimeInterval = 1
    }

    private static let settingsKey = "clipboard.settings"
    private static let shortcutID = "clipboard.open"

    private(set) var history = ClipboardHistory()
    private(set) var isLoading = false
    /// macOS is refusing to share the pasteboard with Tahiti.
    private(set) var isAccessDenied = false
    private(set) var hasStorageFailure = false
    private(set) var isShortcutUnavailable = false
    private(set) var canPaste = false
    /// Set when the shortcut opens the tray, so the view takes keyboard focus once.
    var wantsKeyboardFocus = false
    /// The tray on screen that has the keyboard, if any.
    @ObservationIgnored var keyboardOwner: UUID?

    var settings: ClipboardSettings {
        didSet { settingsDidChange(from: oldValue) }
    }

    @ObservationIgnored let context: ModuleContext
    @ObservationIgnored let storage: ClipboardStorage
    @ObservationIgnored private let moduleID: String
    @ObservationIgnored private let client: PasteboardClient
    @ObservationIgnored private let monitor: ClipboardMonitor
    @ObservationIgnored private let paste: any PasteService
    @ObservationIgnored private let shortcuts: any ShortcutRegistering
    @ObservationIgnored private var activation: Task<Void, Never>?
    @ObservationIgnored private var pendingCapture: Task<Void, Never>?
    @ObservationIgnored private var isActive = false

    init(context: ModuleContext, moduleID: String, dependencies: Dependencies) {
        self.context = context
        self.moduleID = moduleID
        client = PasteboardClient(pasteboard: dependencies.pasteboard)
        monitor = ClipboardMonitor(client: client, frontmostApp: dependencies.frontmostApp)
        paste = dependencies.paste
        shortcuts = dependencies.shortcuts
        settings = context.preferences.load(for: Self.settingsKey) ?? ClipboardSettings()
        storage = ClipboardStorage(
            directory: context.storageDirectory.appending(path: "Clipboard", directoryHint: .isDirectory),
            delay: dependencies.writeDelay
        )
    }

    var items: [ClipboardItem] { history.items }

    func activate() {
        guard !isActive else { return }
        isActive = true
        isLoading = true
        registerShortcut()
        refreshPastePermission()
        monitor.onChange = { [weak self] in self?.capture(source: $0) }
        activation = Task { await load() }
    }

    func deactivate() {
        guard isActive else { return }
        isActive = false
        activation?.cancel()
        monitor.stop()
        monitor.onChange = nil
        shortcuts.unregister(id: Self.shortcutID)
        if settings.clearsOnQuit, !isLoading {
            history.removeUnpinned()
            storage.update(items)
        }
        storage.close()
        history.removeAll()
    }

    func waitUntilLoaded() async {
        await activation?.value
    }

    func toggleCapture() {
        settings.isPaused.toggle()
    }

    func refreshPastePermission() {
        canPaste = paste.isAllowed
    }

    func requestPastePermission() {
        paste.requestAccess()
        refreshPastePermission()
    }
}

// MARK: - Editing

extension ClipboardStore {
    func togglePin(_ item: ClipboardItem) {
        history.togglePin(item.id)
        commit()
    }

    func delete(_ item: ClipboardItem) {
        history.remove(item.id)
        commit()
    }

    func clear(includingPinned: Bool) {
        if includingPinned { history.removeAll() } else { history.removeUnpinned() }
        commit()
    }

    func ignoreSource(of item: ClipboardItem) {
        guard let bundleID = item.sourceBundleID, !settings.ignoredBundleIDs.contains(bundleID) else { return }
        settings.ignoredBundleIDs.append(bundleID)
    }

    /// Copies an item back, closes the island and optionally pastes into the frontmost app.
    func use(_ item: ClipboardItem, asPlainText: Bool = false) async {
        guard var payload = await storage.payload(for: item.id) else {
            delete(item)
            return post("exclamationmark.triangle.fill", String(localized: "This item is no longer available"))
        }
        if asPlainText, let text = ClipboardAnalyzer.plainText(in: payload) { payload = .plainText(text) }
        let succeeded = client.write(payload)
        monitor.markSeen()
        guard succeeded else {
            return post("exclamationmark.triangle.fill", String(localized: "Couldn’t copy this item"))
        }
        history.promote(item.id, at: .now)
        commit()
        context.island.collapse()
        refreshPastePermission()
        guard settings.pastesDirectly, canPaste else {
            return post("checkmark.circle.fill", String(localized: "Copied"))
        }
        // The frontmost app needs a moment to regain keyboard focus from the island.
        try? await Task.sleep(for: .milliseconds(150))
        paste.paste()
    }

    func removeExpired() {
        let count = items.count
        history.enforce(settings.limits, now: .now)
        if items.count != count { storage.update(items) }
    }

    private func commit() {
        storage.update(items)
    }

    private func post(_ symbolName: String, _ title: String) {
        context.notices.post(Notice(
            symbolName: symbolName, title: title, tint: IslandPalette.accentTint, duration: 1.5,
            replacementKey: "clipboard"
        ))
    }
}

// MARK: - Capture

extension ClipboardStore {
    func checkPasteboard() {
        monitor.check()
    }

    private func load() async {
        let result = await storage.load(isPersistent: settings.keepsHistoryOnDisk) { [weak self] succeeded in
            Task { @MainActor in self?.hasStorageFailure = !succeeded }
        }
        guard !Task.isCancelled else { return }
        history = ClipboardHistory(items: result.items)
        // Also covers a previous session that ended without quitting normally.
        if settings.clearsOnQuit { history.removeUnpinned() }
        history.enforce(settings.limits, now: .now)
        if items != result.items { commit() }
        isLoading = false
        updateMonitoring()
        if result.wasRepaired {
            post(
                "wrench.and.screwdriver.fill",
                String(localized: "Clipboard history was damaged and has been repaired")
            )
        }
    }

    private func capture(source: String?) {
        removeExpired()
        switch client.capture(source: source, settings: settings) {
        case .skipped:
            isAccessDenied = false
        case .unreadable:
            // Before 15.4 there is no pasteboard privacy setting; the source app simply never delivered its data.
            if #available(macOS 15.4, *) { isAccessDenied = true }
        case let .content(payload, source):
            isAccessDenied = false
            // One at a time, so that a large image doesn't end up in front of the text copied after it.
            pendingCapture = Task { [previous = pendingCapture] in
                await previous?.value
                await add(payload, source: source, date: .now)
            }
        }
    }

    private func add(_ payload: ClipboardPayload, source: String?, date: Date) async {
        let analysis = Task.detached(priority: .utility) {
            ClipboardAnalyzer.item(for: payload, source: source, date: date)
        }
        guard let item = await analysis.value, isActive, !settings.isPaused else { return }
        let stored = history.insert(item)
        history.enforce(settings.limits, now: .now)
        storage.update(items, adding: payload, for: stored.id)
    }

    private func updateMonitoring() {
        guard isActive, !isLoading, !settings.isPaused else { return monitor.stop() }
        monitor.start()
    }
}

// MARK: - Settings

private extension ClipboardStore {
    func settingsDidChange(from old: ClipboardSettings) {
        guard settings != old else { return }
        context.preferences.save(settings, for: Self.settingsKey)
        guard isActive else { return }
        if settings.isPaused != old.isPaused { updateMonitoring() }
        if settings.limits != old.limits { removeExpired() }
        if settings.keepsHistoryOnDisk != old.keepsHistoryOnDisk {
            storage.setPersistent(settings.keepsHistoryOnDisk)
        }
        if settings.shortcut != old.shortcut { registerShortcut() }
        if settings.pastesDirectly, !old.pastesDirectly, !paste.isAllowed { requestPastePermission() }
    }

    func registerShortcut() {
        guard let combo = settings.shortcut else {
            shortcuts.unregister(id: Self.shortcutID)
            isShortcutUnavailable = false
            return
        }
        isShortcutUnavailable = !shortcuts.register(combo, id: Self.shortcutID) { [weak self] in self?.toggleTray() }
    }

    func toggleTray() {
        let island = context.island
        if island.isExpanded, island.selectedModuleID == moduleID, keyboardOwner == nil {
            // Opened by hovering: hand it the keyboard instead of closing it.
            island.expand(moduleID: moduleID)
        } else {
            island.toggle(moduleID: moduleID)
        }
        wantsKeyboardFocus = context.island.isExpanded
    }
}
