import AppKit
import TahitiUI

@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let registry: ModuleRegistry
    private let preferences: ShellPreferences
    private let actions: MenuActions
    private var statusItem: NSStatusItem?
    private var visibility: ObservationLoop<Bool>?

    init(registry: ModuleRegistry, preferences: ShellPreferences, actions: MenuActions) {
        self.registry = registry
        self.preferences = preferences
        self.actions = actions
    }

    func start() {
        visibility = ObservationLoop { [preferences] in
            preferences.settings.showsMenuBarIcon
        } apply: { [weak self] in
            $0 ? self?.show() : self?.hide()
        }
    }

    func stop() {
        visibility?.cancel()
        hide()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let open = actions.item(String(localized: "Open Island"), #selector(MenuActions.openIsland))
        if let shortcut = preferences.settings.shortcut?.menuEquivalent {
            open.keyEquivalent = shortcut.key
            open.keyEquivalentModifierMask = shortcut.modifiers
        }
        menu.addItem(open)
        menu.addItem(.separator())
        for descriptor in registry.enabled.map(\.descriptor) {
            let item = actions.item(descriptor.title, #selector(MenuActions.openModule))
            item.representedObject = descriptor.id
            item.image = NSImage(systemSymbolName: descriptor.symbolName, accessibilityDescription: nil)
            menu.addItem(item)
        }
        menu.addItem(.separator())
        menu.addItem(actions.settingsItem())
        menu.addItem(actions.updateItem())
        menu.addItem(actions.aboutItem())
        menu.addItem(.separator())
        menu.addItem(actions.quitItem())
    }

    private func show() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(named: "MenuBarIcon")
        item.button?.setAccessibilityLabel("Tahiti")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    private func hide() {
        if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
        statusItem = nil
    }
}
