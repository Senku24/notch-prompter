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

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Unit tests host this app; keep the UI out of the way.
        if NSClassFromString("XCTestCase") != nil { return }

        model = AppModel()
        controller = PrompterController(model: model)
        model.togglePrompter = { [weak self] in self?.togglePrompter() }
        controller.onEdit = { [weak self] in self?.showEditor() }
        buildStatusItem()

        // Debug/verification flags: `-autoStart YES` shows the panel without any window or activation.
        if UserDefaults.standard.bool(forKey: "autoStart") {
            controller.show()
        } else {
            showEditor()
        }
    }

    func applicationWillTerminate(_ notification: Notification) { model?.saveNow() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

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
        let quit = NSMenuItem(title: "Quit NotchPrompt", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        startItem.title = model.prompterVisible ? "Stop Prompter" : "Start Prompter"
        startItem.isEnabled = model.prompterVisible || model.canStart
    }

    @objc private func menuToggle() { controller.toggle() }
    @objc private func menuEditor() { showEditor() }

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
