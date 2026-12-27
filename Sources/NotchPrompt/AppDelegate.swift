import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var model: AppModel!
    private var controller: PrompterController!
    private let hotKeys = HotKeyCenter()
    private var statusItem: NSStatusItem!
    private var editor: NSWindow?
    private var settings: NSWindow?
    private var welcome: NSWindow?
    private(set) var tour: Tour?
    /// Where the user was before opening a window here, so starting a script can hand focus straight back.
    private var previousApp: NSRunningApplication?

    private static let website = "https://github.com/Senku24/notch-prompter"

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Unit tests host this app; keep the UI out of the way.
        if NSClassFromString("XCTestCase") != nil { return }

        #if DEBUG
        model = DebugSupport.model() ?? AppModel()
        #else
        model = AppModel()
        #endif
        controller = PrompterController(model: model)
        model.togglePrompter = { [weak self] in self?.startOrMinimize() }
        model.hidePrompter = { [weak self] in self?.controller.hide() }
        model.showEditor = { [weak self] in self?.showEditor() }
        model.checkHotKeys = { [weak self] in self?.checkHotKeys() }
        model.suspendHotKeys = { [weak self] off in off ? self?.hotKeys.register([:], prompterVisible: false) : self?.registerHotKeys() }
        controller.onEdit = { [weak self] in self?.showEditor() }
        controller.onVisibility = { [weak self] in self?.registerHotKeys() }
        hotKeys.onAction = { [weak self] action in
            guard let self else { return }
            if let tour, tour.isOpen { tour.perform(action) } else if action == .toggle { startOrMinimize() } else { controller.perform(action, confirm: true) }
        }
        registerHotKeys()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(appActivated), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(windowClosed), name: NSWindow.willCloseNotification, object: nil)
        NSApp.mainMenu = MainMenu.build(target: self)
        buildStatusItem()

        #if DEBUG
        if DebugSupport.run(model: model, controller: controller, app: self) { return }
        #endif
        if !model.prefs.welcomed {
            showWelcome()
        } else if model.showOnLaunch, model.canStart {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.controller.show() }
        } else {
            showEditor()
        }
    }

    /// Changes that can't be saved are only given up when the user says so.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        controller?.hide()
        guard let model, !model.saveNow() else { return .terminateNow }
        showEditor()
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L.quitUnsaved
        alert.informativeText = L.quitUnsavedDetail
        alert.addButton(withTitle: L.keepAppOpen)
        alert.addButton(withTitle: L.quitWithoutSaving).hasDestructiveAction = true
        return alert.runModal() == .alertSecondButtonReturn ? .terminateNow : .terminateCancel
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }

    /// Opening the app again (Finder, Dock, Spotlight) brings the editor back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showEditor() }
        return true
    }

    // MARK: Shortcuts

    private func registerHotKeys() {
        tour?.use(model.hotKeys)
        hotKeys.register(model.hotKeys, prompterVisible: model.prompterVisible || tour?.model.prompterVisible == true)
    }

    /// Try every shortcut once, so Settings can say which ones are taken.
    private func checkHotKeys() {
        hotKeys.register(model.hotKeys, prompterVisible: true)
        model.unavailableHotKeys = hotKeys.unavailable
        registerHotKeys()
    }

    // MARK: Menu bar item

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "text.alignleft", accessibilityDescription: L.appName)
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let e = model.engine, visible = model.prompterVisible
        func add(_ title: String, _ hotKey: HotKeyAction? = nil, enabled: Bool = true, _ run: @escaping @MainActor () -> Void) {
            let i = ActionItem(title: title, run: run)
            i.isEnabled = enabled
            if let k = hotKey.flatMap({ model.hotKeys[$0] })?.menuEquivalent { i.keyEquivalent = k.key; i.keyEquivalentModifierMask = k.mask }
            menu.addItem(i)
        }
        add(visible ? L.minimizePrompter : e.canResume ? L.resumePrompter : L.startPrompter, .toggle, enabled: visible || model.canStart) { [weak self] in
            self?.startOrMinimize()
        }
        if visible {
            // The overlay can't take keyboard focus, so its way out of a voice problem has to be here as well.
            if e.followsVoice, model.voiceFollower.state.isProblem { add(L.useTimer) { [weak self] in self?.controller.useTimer() } }
            add(e.isPaused ? L.resume : L.pause, .pause, enabled: e.phase == .running) { [weak self] in self?.controller.perform(.pause) }
            for action in [HotKeyAction.slower, .faster] where !e.followsVoice {
                add(action.title, action) { [weak self] in self?.controller.perform(action, confirm: true) }
            }
            for action in [HotKeyAction.back, .forward] {
                add(action.title, action) { [weak self] in self?.controller.perform(action) }
            }
        }
        if visible || e.canResume { add(L.startOver) { [weak self] in self?.leavingEditor { $0.startOver() } } }
        menu.addItem(.separator())
        add(L.openEditor) { [weak self] in self?.showEditor() }
        let settings = ActionItem(title: L.settings) { [weak self] in self?.showSettings() }
        settings.keyEquivalent = ","
        menu.addItem(settings)
        menu.addItem(.separator())
        add(L.about) { [weak self] in self?.showAbout() }
        let quit = ActionItem(title: L.quit) { NSApp.terminate(nil) }
        quit.keyEquivalent = "q"
        menu.addItem(quit)
    }

    // MARK: Windows

    @objc func showEditor() {
        endWelcome()
        if editor == nil {
            let host = NSHostingController(rootView: EditorView(model: model))
            host.sceneBridgingOptions = [.toolbars, .title]
            let w = NSWindow(contentViewController: host)
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            w.setContentSize(NSSize(width: 900, height: 580))
            w.title = L.appName
            w.isReleasedWhenClosed = false
            w.center()
            w.setFrameAutosaveName("Editor2")
            editor = w
        }
        present(editor!)
    }

    @objc func showSettings() {
        if settings == nil { settings = makeSettingsWindow(model) }
        present(settings!)
    }

    @objc func showWelcome() {
        if let welcome, tour?.isOpen == true { return present(welcome) }
        controller.hide()       // shortcuts belong to the tour from here on
        let tour = tour ?? makeTour()
        tour.open(like: model)
        let host = NSHostingController(rootView: WelcomeView(model: model, tour: tour, write: { [weak self] in
            if self?.model.library.scripts.isEmpty == true { self?.model.addScript() }
            self?.showEditor()
        }, practice: { [weak self] in
            guard let self else { return }
            let known = model.library.scripts.first { $0.name == L.practiceTitle }
            let isOpen = known != nil ? model.select(known?.id) : model.addScript(text: L.practiceScript, name: L.practiceTitle)
            endWelcome()
            guard isOpen else { return showEditor() }       // it says there what went wrong
            controller.show(fromStart: true)
            handFocusBack()
        }, skip: { [weak self] in self?.showEditor() }))
        host.sizingOptions = []
        let w = NSWindow(contentViewController: host)
        w.styleMask = [.titled, .closable, .fullSizeContentView]
        w.titleVisibility = .hidden
        w.titlebarAppearsTransparent = true
        w.title = L.welcomeMenu
        w.appearance = NSAppearance(named: .darkAqua)
        w.isReleasedWhenClosed = false
        w.isMovableByWindowBackground = true
        if let screen = PrompterController.screen(model.display)?.visibleFrame {
            // On the prompter's display and low enough to leave it in view.
            w.setContentSize(WelcomeView.size)
            w.setFrameOrigin(NSPoint(x: screen.midX - w.frame.width / 2, y: max(screen.minY, screen.maxY - 230 - w.frame.height)))
        }
        welcome = w
        present(w)
    }

    private func makeTour() -> Tour {
        let t = Tour(like: model)
        t.controller.onVisibility = { [weak self] in self?.registerHotKeys() }
        t.controller.onEdit = { [weak self] in self?.showEditor() }
        tour = t
        return t
    }

    /// Closing the window also ends the tour, see `windowClosed`.
    private func endWelcome() {
        if tour?.isOpen == true { welcome?.close() }       // not isVisible: that is false while the app is hidden
    }

    @objc func showAbout() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(options: [.credits: NSAttributedString(
            string: L.aboutCredits, attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])])
    }

    @objc func newScript() { showEditor(); model.addScript() }
    @objc func importScript() {
        showEditor()
        DispatchQueue.main.async { NotificationCenter.default.post(name: .importScript, object: nil) }
    }
    @objc func openHelp() { open(Self.website + "/blob/main/docs/HELP.md") }
    @objc func openPrivacy() { open(Self.website + "/blob/main/PRIVACY.md") }
    private func open(_ address: String) { if let url = URL(string: address) { NSWorkspace.shared.open(url) } }

    /// A Dock icon and a menu bar while there is a window to work in; only the menu bar item otherwise.
    private func present(_ window: NSWindow) {
        remember(NSWorkspace.shared.frontmostApplication)
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func remember(_ app: NSRunningApplication?) {
        if let app, app.processIdentifier != ProcessInfo.processInfo.processIdentifier { previousApp = app }
    }

    @objc private func appActivated(_ note: Notification) {
        remember(note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
    }

    @objc private func windowClosed(_ note: Notification) {
        if let w = note.object as? NSWindow, w === welcome {
            model.prefs.welcomed = true
            tour?.close()
            welcome = nil
            DispatchQueue.main.async { w.contentViewController = nil }      // or its animations would run on, unseen
        }
        DispatchQueue.main.async { [weak self] in self?.leaveDockIfIdle() }
    }

    /// Counts every titled window, the About panel included.
    private func leaveDockIfIdle() {
        let open = NSApp.windows.contains { $0.styleMask.contains(.titled) && ($0.isVisible || $0.isMiniaturized) }
        if !open { NSApp.setActivationPolicy(.accessory) }
    }

    /// Starting from the editor puts it away and returns to the app the user was in, usually the call.
    private func startOrMinimize() { leavingEditor { $0.toggle() } }

    private func leavingEditor(_ act: (PrompterController) -> Void) {
        endWelcome()
        let starting = !model.prompterVisible
        act(controller)
        guard starting, model.prompterVisible, let editor, editor.isKeyWindow else { return }
        editor.orderOut(nil)
        handFocusBack()
    }

    private func handFocusBack() {
        leaveDockIfIdle()
        if let app = previousApp { NSApp.yieldActivation(to: app); app.activate() }
    }
}

/// Menu item with its action attached.
private final class ActionItem: NSMenuItem {
    private let run: @MainActor () -> Void
    init(title: String, run: @escaping @MainActor () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }
    required init(coder: NSCoder) { fatalError("not used") }
    @objc private func fire() { MainActor.assumeIsolated { run() } }
}
