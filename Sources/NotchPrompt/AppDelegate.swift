import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var model: AppModel!
    private var controller: PrompterController!
    private var statusItem: NSStatusItem!
    private var editorWindow: NSWindow?
    private var previousApp: NSRunningApplication?
    private let startItem = NSMenuItem()
    private let launchItem = NSMenuItem()
    private let showOnLaunchItem = NSMenuItem()
    private let prefs = Preferences()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Unit tests host this app; keep the UI out of the way.
        if NSClassFromString("XCTestCase") != nil { return }

        model = AppModel()
        controller = PrompterController(model: model)
        model.togglePrompter = { [weak self] in self?.togglePrompter() }
        controller.onEdit = { [weak self] in self?.showEditor() }
        buildStatusItem()

        #if DEBUG
        // Verification flag: `-autoStart YES` pops the overlay without any window or activation.
        let forced = UserDefaults.standard.bool(forKey: "autoStart")
        #else
        let forced = false
        #endif

        if (forced || prefs.showOnLaunch) && model.canStart {
            // Pop out of the notch right away; the editor stays one click away (✎ on the overlay or the menu).
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.controller.show() }
        } else {
            showEditor()
        }
    }

    func applicationWillTerminate(_ notification: Notification) { model?.saveNow() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// Re-opening the app (Finder/Dock/Spotlight) brings the editor back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showEditor()
        return true
    }

    // MARK: Status item

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "text.alignleft", accessibilityDescription: "NotchPrompt")
        let menu = NSMenu()
        menu.delegate = self
        startItem.target = self
        startItem.action = #selector(menuToggle)
        menu.addItem(startItem)
        let edit = NSMenuItem(title: "Open Editor…", action: #selector(menuEditor), keyEquivalent: ",")
        edit.target = self
        menu.addItem(edit)
        menu.addItem(.separator())
        showOnLaunchItem.title = "Pop Out at Launch"
        showOnLaunchItem.target = self
        showOnLaunchItem.action = #selector(menuShowOnLaunch)
        menu.addItem(showOnLaunchItem)
        launchItem.title = "Launch at Login"
        launchItem.target = self
        launchItem.action = #selector(menuLaunchAtLogin)
        menu.addItem(launchItem)
        menu.addItem(.separator())
        let about = NSMenuItem(title: "About NotchPrompt", action: #selector(menuAbout), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        let quit = NSMenuItem(title: "Quit NotchPrompt", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        startItem.title = model.prompterVisible ? "Minimize Prompter" : "Start Prompter"
        startItem.isEnabled = model.prompterVisible || model.canStart
        showOnLaunchItem.state = prefs.showOnLaunch ? .on : .off
        launchItem.state = LaunchAtLogin.isEnabled ? .on : .off
    }

    @objc private func menuToggle() { controller.toggle() }
    @objc private func menuEditor() { showEditor() }
    @objc private func menuShowOnLaunch() { prefs.showOnLaunch.toggle() }
    @objc private func menuLaunchAtLogin() { LaunchAtLogin.set(!LaunchAtLogin.isEnabled) }
    @objc private func menuAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: NSAttributedString(string: "A local teleprompter that lives in your notch.\nNo accounts, no networking, no capture permissions.")
        ])
    }

    // MARK: Editor window

    private func showEditor() {
        let front = NSWorkspace.shared.frontmostApplication
        if front?.processIdentifier != ProcessInfo.processInfo.processIdentifier { previousApp = front }

        if editorWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 520),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable],
                             backing: .buffered, defer: false)
            w.title = "NotchPrompt"
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: EditorView(model: model, engine: model.engine))
            w.center()
            w.setFrameAutosaveName("EditorWindow")
            editorWindow = w
        }
        NSApp.activate()
        editorWindow?.makeKeyAndOrderFront(nil)
    }

    /// Starting hands focus straight back to the app the user was in (the meeting).
    private func togglePrompter() {
        let starting = !controller.isVisible
        controller.toggle()
        guard starting, controller.isVisible, let w = editorWindow, w.isKeyWindow else { return }
        w.orderOut(nil)
        previousApp?.activate()
    }
}
