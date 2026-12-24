import AppKit

/// Wingmate has no visible menu bar, but text fields only get Cut, Copy, Paste, Select All and
/// Undo through the main menu's key equivalents: this invisible menu provides them.
@MainActor
enum EditMenu {
    static func make() -> NSMenu {
        let main = NSMenu()
        let appItem = NSMenuItem()
        appItem.submenu = NSMenu(title: "Wingmate")
        main.addItem(appItem)

        let edit = NSMenu(title: "Edit")
        edit.addItem(item("Undo", #selector(UndoManager.undo), "z"))
        edit.addItem(item("Redo", #selector(UndoManager.redo), "z", [.command, .shift]))
        edit.addItem(.separator())
        edit.addItem(item("Cut", #selector(NSText.cut(_:)), "x"))
        edit.addItem(item("Copy", #selector(NSText.copy(_:)), "c"))
        edit.addItem(item("Paste", #selector(NSText.paste(_:)), "v"))
        edit.addItem(item("Select All", #selector(NSText.selectAll(_:)), "a"))
        let editItem = NSMenuItem()
        editItem.submenu = edit
        main.addItem(editItem)
        if AppInfo.isDevWindow { main.addItem(displayMenu()) }
        return main
    }

    /// The Dev window: notched, external or a notchless MacBook's display (spec U-23, U-36).
    private static func displayMenu() -> NSMenuItem {
        let window = DevNotchWindow.shared
        let toggle = item("External Display (No Notch)", #selector(DevNotchWindow.toggleExternal(_:)), "e", [.command, .option])
        toggle.target = window
        let notchless = item("MacBook Without a Notch", #selector(DevNotchWindow.toggleNotchlessMac(_:)), "m", [.command, .option])
        notchless.target = window
        let menu = NSMenu(title: "Display")
        menu.addItem(toggle)
        menu.addItem(notchless)
        // A main menu item shows only with a title.
        let display = NSMenuItem(title: "Display", action: nil, keyEquivalent: "")
        display.submenu = menu
        return display
    }

    private static func item(
        _ title: String, _ action: Selector, _ key: String, _ modifiers: NSEvent.ModifierFlags = .command
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        return item
    }
}
