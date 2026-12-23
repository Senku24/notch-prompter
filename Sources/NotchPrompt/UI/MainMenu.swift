import AppKit

/// The menu bar shown while a window is open. Without an Edit menu, ⌘C, ⌘V and ⌘Z would not work in the editor.
@MainActor
enum MainMenu {
    static func build(target: AppDelegate) -> NSMenu {
        let bar = NSMenu()
        func menu(_ title: String, _ items: [NSMenuItem]) -> NSMenu {
            let m = NSMenu(title: title)
            m.items = items
            let holder = NSMenuItem()
            holder.submenu = m
            bar.addItem(holder)
            return m
        }
        func item(_ title: String, _ action: Selector?, _ key: String = "", _ mask: NSEvent.ModifierFlags = .command, to target: AnyObject? = nil) -> NSMenuItem {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
            i.keyEquivalentModifierMask = mask
            i.target = target
            return i
        }

        _ = menu(L.appName, [
            item(L.about, #selector(AppDelegate.showAbout), to: target), .separator(),
            item(L.settings, #selector(AppDelegate.showSettings), ",", to: target), .separator(),
            item(L.hideApp, #selector(NSApplication.hide(_:)), "h"),
            item(L.hideOthers, #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
            item(L.showAll, #selector(NSApplication.unhideAllApplications(_:))), .separator(),
            item(L.quit, #selector(NSApplication.terminate(_:)), "q")])
        _ = menu(L.fileMenu, [
            item(L.newScript, #selector(AppDelegate.newScript), "n", to: target),
            item(L.importScript, #selector(AppDelegate.importScript), "o", to: target), .separator(),
            item(L.closeWindow, #selector(NSWindow.performClose(_:)), "w")])
        _ = menu(L.editMenu, [
            item(L.undo, Selector(("undo:")), "z"), item(L.redo, Selector(("redo:")), "z", [.command, .shift]), .separator(),
            item(L.cut, #selector(NSText.cut(_:)), "x"), item(L.copy, #selector(NSText.copy(_:)), "c"),
            item(L.paste, #selector(NSText.paste(_:)), "v"), item(L.selectAll, #selector(NSText.selectAll(_:)), "a")])
        let windows = menu(L.windowMenu, [
            item(L.minimizeWindow, #selector(NSWindow.performMiniaturize(_:)), "m"),
            item(L.zoom, #selector(NSWindow.performZoom(_:))), .separator(),
            item(L.openEditor, #selector(AppDelegate.showEditor), "0", to: target)])
        let help = menu(L.helpMenu, [
            item(L.help, #selector(AppDelegate.openHelp), "?", to: target),
            item(L.welcomeMenu, #selector(AppDelegate.showWelcome), to: target),
            item(L.privacyPolicy, #selector(AppDelegate.openPrivacy), to: target)])
        NSApp.windowsMenu = windows
        NSApp.helpMenu = help
        return bar
    }
}
