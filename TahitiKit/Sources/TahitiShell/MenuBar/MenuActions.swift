import AppKit
import TahitiUI

/// Target of the status item menu and of the main menu.
@MainActor
final class MenuActions: NSObject {
    private let island: IslandState
    private let updater: any AppUpdater
    private let showSettings: (SettingsPage?) -> Void

    init(island: IslandState, updater: any AppUpdater, showSettings: @escaping (SettingsPage?) -> Void) {
        self.island = island
        self.updater = updater
        self.showSettings = showSettings
    }

    @objc func openIsland(_: Any?) {
        island.expand()
    }

    @objc func openModule(_ sender: NSMenuItem) {
        island.expand(moduleID: sender.representedObject as? String)
    }

    @objc func openSettings(_: Any?) {
        showSettings(nil)
    }

    @objc func openAbout(_: Any?) {
        showSettings(.about)
    }

    @objc func checkForUpdates(_: Any?) {
        updater.check()
    }

    func showModuleSettings(_ id: String?) {
        showSettings(id.map(SettingsPage.module))
    }

    func settingsItem() -> NSMenuItem {
        item(String(localized: "Settings…"), #selector(openSettings), key: ",")
    }

    func aboutItem() -> NSMenuItem {
        item(String(localized: "About Tahiti"), #selector(openAbout))
    }

    func updateItem() -> NSMenuItem {
        let title = updater.availableVersion.map { String(localized: "Update to Tahiti \($0)…") }
        return item(title ?? String(localized: "Check for Updates…"), #selector(checkForUpdates))
    }

    func quitItem() -> NSMenuItem {
        NSMenuItem(
            title: String(localized: "Quit Tahiti"), action: #selector(NSApplication.terminate), keyEquivalent: "q"
        )
    }

    func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }
}
