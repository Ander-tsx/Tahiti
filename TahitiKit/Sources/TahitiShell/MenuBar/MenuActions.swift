import AppKit
import TahitiUI

/// Target of the status item menu and of the main menu.
@MainActor
final class MenuActions: NSObject {
    private let island: IslandState
    private let showSettings: (SettingsPage?) -> Void

    init(island: IslandState, showSettings: @escaping (SettingsPage?) -> Void) {
        self.island = island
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

    func showModuleSettings(_ id: String?) {
        showSettings(id.map(SettingsPage.module))
    }

    func settingsItem() -> NSMenuItem {
        item(String(localized: "Settings…"), #selector(openSettings), key: ",")
    }

    func aboutItem() -> NSMenuItem {
        item(String(localized: "About Tahiti"), #selector(openAbout))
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
