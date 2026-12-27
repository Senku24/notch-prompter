#if DEBUG
import AppKit
import SwiftUI

/// Development only: `-demo YES` runs on throwaway data, `-snapshots overlay` or `-snapshots windows` walks through every state and writes PNGs, `-snapshots tour` walks through the first run, `-snapshots store` takes the pictures for the App Store, then quits.
@MainActor
enum DebugSupport {
    static var isDemo: Bool { UserDefaults.standard.bool(forKey: "demo") }

    static func model() -> AppModel? {
        guard isDemo else { return nil }
        let name = "NotchPromptDemo-" + (UserDefaults.standard.string(forKey: "snapshots") ?? "run"), defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? FileManager.default.removeItem(at: root)
        var library = ScriptLibrary(root: root)
        _ = try? library.add(text: "Hi, I'm glad we could do this today.\nBefore we start, a quick word about how the interview works.", name: "Interview intro")
        _ = try? library.add(text: "Good morning everyone. Three updates this week.\n\nFirst, the beta is out and the first reports are good.", name: "Weekly update")
        _ = try? library.add(text: """
        Thanks for joining. Today I want to show you how the new dashboard works, starting with the part most of you asked about.

        First, the overview. Every number on this page updates while you watch, so you can keep it open during a launch.

        Then we'll look at reports, and how to share one with your team in two clicks.
        """, name: "Product demo")
        let prefs = Preferences(defaults: defaults)
        prefs.welcomed = true
        let model = AppModel(library: library, prefs: prefs)
        return model
    }

    /// Returns true when it takes over the launch.
    static func run(model: AppModel, controller: PrompterController, app: AppDelegate) -> Bool {
        if let part = UserDefaults.standard.string(forKey: "snapshots") { Task { await snapshots(part, model, controller, app) }; return true }
        if UserDefaults.standard.bool(forKey: "autoStart") { controller.show(); return true }
        return false
    }

    private static func snapshots(_ part: String, _ m: AppModel, _ c: PrompterController, _ app: AppDelegate) async {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("snapshots-" + part)
        try? FileManager.default.removeItem(at: out)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        func panel(_ name: String) { NSApp.windows.first { $0 is PrompterPanel }.map { save($0, out, name) } }

        if part == "voice" {
            m.voice = true
            c.show()
            NSApp.windows.forEach { $0.sharingType = .readOnly }
            for i in 0..<40 {
                await wait(1)
                print(i, m.voiceFollower.state, m.engine.phase, "\(Int(m.engine.progress))/\(Int(m.engine.totalWeight))")
                if i == 12 || i == 20 { panel("voice-\(i)") }
                if m.engine.phase == .finished || m.engine.phase == .idle { break }
            }
            c.hide(); await wait(0.6)
            c.show(); await wait(1.5)
            NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.screensDidSleepNotification, object: nil); await wait(0.3)
            print("display asleep:", m.engine.isPaused && m.voiceFollower.state == .idle ? "paused, not listening ✓" : "\(m.engine.phase) \(m.voiceFollower.state) ✗")
            c.hide(); await wait(0.6)
            m.addScript(text: "--- 🙂 ---"); c.show(); await wait(1.5); panel("voice-nothing")
            print("script without words:", m.voiceFollower.state == .nothingToRead ? "not listening ✓" : "\(m.voiceFollower.state) ✗")
            c.useTimer(); await wait(0.3); panel("voice-timer")
            m.checkHotKeys(); print("shortcuts refused:", m.unavailableHotKeys.map(\.rawValue))
        } else if part == "store" {
            func views<V: NSView>(_ type: V.Type, in view: NSView?) -> [V] {
                guard let view else { return [] }
                return (view as? V).map { [$0] } ?? view.subviews.flatMap { views(type, in: $0) }
            }
            m.width = .large; m.fontSize = 26; m.countdown = 0; m.opacity = 1
            c.show(); NSApp.windows.forEach { $0.sharingType = .readOnly }
            await wait(1.8); panel("reading")
            c.hide(); await wait(0.6)
            m.voice = true; c.show(fromStart: true); NSApp.windows.forEach { $0.sharingType = .readOnly }
            for _ in 0..<60 where m.engine.progress < 11 { await wait(0.25) }
            panel("voice")
            c.hide(); m.voice = false; await wait(0.6)
            drawActive(); app.showEditor(); await wait(1.2)
            guard let editor = NSApp.windows.first(where: { $0.frameAutosaveName == "Editor2" }) else { return }
            NSApp.activate(ignoringOtherApps: true); editor.makeKeyAndOrderFront(nil); drawActive(editor); await wait(1)
            let root = editor.contentView?.superview
            for pace in views(NSSegmentedControl.self, in: root) where pace.segmentCount == 3 { pace.selectedSegment = 1; pace.sendAction(pace.action, to: pace.target) }
            m.engine.load(position: 0); m.setLength(30); await wait(0.6); save(editor, out, "length")
            if let field = views(NSSearchField.self, in: root).first {
                editor.makeFirstResponder(field); field.currentEditor()?.insertText("first reports"); await wait(1)
                if let hit = m.library.scripts.first(where: { m.matches($0, "first reports") }) { m.select(hit.id) }
                await wait(0.8); save(editor, out, "search")
            }
            app.showSettings(); await wait(1)
            for w in NSApp.windows { if let tabs = w.contentViewController as? NSTabViewController { w.makeKeyAndOrderFront(nil); drawActive(w); tabs.selectedTabViewItemIndex = 1; await wait(1); save(w, out, "settings") } }
        } else if part == "tour" {
            m.prefs.welcomed = false
            drawActive(); app.showWelcome(); await wait(1)
            guard let tour = app.tour, let w = NSApp.windows.first(where: { $0.title == L.welcomeMenu }) else { return }
            drawActive(w); await wait(0.5); save(w, out, "opening")
            tour.perform(.toggle)
            NSApp.windows.forEach { $0.sharingType = .readOnly }
            await wait(2); save(w, out, "pause"); panel("pause-panel")
            NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.screensDidSleepNotification, object: nil); await wait(1.8)
            print("display asleep:", tour.stage, tour.isDone); tour.controller.startOver(); await wait(0.5)
            tour.controller.perform(.pause); await wait(0.6); save(w, out, "pause-done"); await wait(1.6)
            print("after pausing:", tour.stage)
            save(w, out, "scroll"); panel("scroll-panel"); await wait(12)
            print("left alone, it says it again:", tour.stage, tour.model.engine.phase, Int(tour.model.engine.progress))
            tour.model.engine.setScrubbing(true); await wait(0.3); tour.model.engine.setScrubbing(false); await wait(1.8)
            print("after scrolling:", tour.stage); save(w, out, "hide"); panel("hide-panel")
            tour.perform(.toggle); await wait(1); save(w, out, "hidden"); print("hidden:", tour.stage, tour.isDone, tour.model.prompterVisible)
            tour.perform(.toggle); await wait(1.9); save(w, out, "cards"); print("after hiding and showing:", tour.stage)
            await wait(3); save(w, out, "ending"); panel("ending-panel")
            app.showWelcome(); print("asked for again while open:", tour.stage)
            NSApp.hide(nil); await wait(0.5); app.showEditor(); await wait(0.8)
            print("editor opened while hidden: tour open", tour.isOpen, "window empty", w.contentViewController == nil)
            app.showWelcome(); await wait(0.5); tour.begin(); await wait(1); print("replayed:", tour.stage, "microphone:", tour.model.voice)
            NSApp.windows.first { $0.title == L.welcomeMenu && $0.isVisible }?.close(); await wait(0.6)
            print("closed:", m.prefs.welcomed, tour.model.prompterVisible, "own scripts:", m.library.scripts.count, "selected at:", m.engine.progress)
        } else if part == "overlay" {
        c.show()
        NSApp.windows.forEach { $0.sharingType = .readOnly }      // so our own capture sees the panel
        for i in 0..<8 { await wait(0.06); panel("open-\(i)") }
        await wait(0.8); panel("countdown")
        await wait(2.6); panel("reading")
        for i in 0..<6 { await wait(0.35); panel("glide-\(i)") }
        c.perform(.faster, confirm: true); await wait(0.3); panel("speed")
        await wait(1.3); c.debugHover(true); await wait(0.5); panel("controls"); c.debugHover(false)
        c.perform(.pause); await wait(0.4); panel("paused")
        c.perform(.pause); m.engine.seek(to: m.engine.totalWeight - 1); await wait(1.8); panel("finished")
        c.hide(); for i in 0..<5 { await wait(0.06); panel("close-\(i)") }
        await wait(0.5)
        m.lines = 5; m.width = .large; m.countdown = 0; c.show(); await wait(1.5); panel("large"); c.hide(); await wait(0.5)
        m.lines = 2; m.width = .small; c.show(); await wait(1.5); c.perform(.pause); await wait(0.3); panel("small"); c.hide(); await wait(0.5)
        } else {
        app.showEditor(); app.showSettings(); app.showWelcome(); await wait(1.2)
        for w in NSApp.windows where w.isVisible {
            NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil); await wait(0.4)      // active colours
            if w.frameAutosaveName == "Editor2" { save(w, out, "editor") }
            if w.title == L.welcomeMenu { save(w, out, "welcome") }
            guard let tabs = w.contentViewController as? NSTabViewController else { continue }
            for i in tabs.tabViewItems.indices { tabs.selectedTabViewItemIndex = i; await wait(0.7); save(w, out, "settings-\(i)") }
        }
        }
        print("snapshots: \(out.path)")
        NSApp.terminate(nil)
    }

    /// The colours of the window in use, also while the Mac is locked and no app can be the active one.
    private static func drawActive(_ window: NSWindow? = nil) {
        let yes: @convention(block) (AnyObject) -> Bool = { _ in true }
        func answerYes(_ type: AnyClass, _ names: [String]) {
            for name in names { if let method = class_getInstanceMethod(type, NSSelectorFromString(name)) { class_replaceMethod(type, NSSelectorFromString(name), imp_implementationWithBlock(yes), method_getTypeEncoding(method)) } }
        }
        answerYes(object_getClass(NSApp)!, ["isActive"])
        answerYes(window.map { object_getClass($0)! } ?? NSWindow.self, ["isKeyWindow", "isMainWindow", "_hasActiveAppearance", "_hasActiveControls", "_hasKeyAppearance", "_hasMainAppearance"])
        guard let window else { return }
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: NSApp)
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didBecomeMainNotification] { NotificationCenter.default.post(name: name, object: window) }
        window.contentView?.superview?.needsDisplay = true
    }

    /// An app may capture its own windows without Screen Recording access; the public call for it is gone, the symbol isn't.
    private static func save(_ window: NSWindow, _ folder: URL, _ name: String) {
        typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let symbol = dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage") else { return }
        let f = window.frame, top = NSScreen.screens[0].frame.maxY
        let bounds = CGRect(x: f.minX, y: top - f.maxY, width: f.width, height: f.height)
        let image = unsafeBitCast(symbol, to: Capture.self)(bounds, 1 << 3, UInt32(window.windowNumber), 1 << 0)?.takeRetainedValue()
        guard let image, let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { print("no image: \(name)"); return }
        try? png.write(to: folder.appendingPathComponent(name + ".png"))
    }
}
#endif
