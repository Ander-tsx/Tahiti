import AppKit

/// Never visible in an agent app, but it provides the standard shortcuts, such as ⌘C and ⌘W, to its windows.
@MainActor
enum MainMenu {
    static func make(actions: MenuActions) -> NSMenu {
        let menu = NSMenu()
        menu.addSubmenu("Tahiti", items: [actions.aboutItem(), actions.settingsItem(), actions.quitItem()])
        menu.addSubmenu(String(localized: "Edit"), items: [
            NSMenuItem(title: String(localized: "Undo"), action: Selector(("undo:")), keyEquivalent: "z"),
            NSMenuItem(title: String(localized: "Redo"), action: Selector(("redo:")), keyEquivalent: "Z"),
            NSMenuItem(title: String(localized: "Cut"), action: #selector(NSText.cut), keyEquivalent: "x"),
            NSMenuItem(title: String(localized: "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
            NSMenuItem(title: String(localized: "Paste"), action: #selector(NSText.paste), keyEquivalent: "v"),
            NSMenuItem(title: String(localized: "Select All"), action: #selector(NSText.selectAll), keyEquivalent: "a"),
        ])
        menu.addSubmenu(String(localized: "Window"), items: [
            NSMenuItem(
                title: String(localized: "Close"), action: #selector(NSWindow.performClose), keyEquivalent: "w"
            ),
            NSMenuItem(
                title: String(localized: "Minimize"), action: #selector(NSWindow.performMiniaturize), keyEquivalent: "m"
            ),
        ])
        return menu
    }
}

private extension NSMenu {
    func addSubmenu(_ title: String, items: [NSMenuItem]) {
        let submenu = NSMenu(title: title)
        items.forEach(submenu.addItem)
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        addItem(item)
    }
}
