import AppKit
import SwiftUI

/// The Settings window: one pane per topic, in a standard toolbar.
@MainActor
func makeSettingsWindow(_ model: AppModel) -> NSWindow {
    let tabs = NSTabViewController()
    tabs.tabStyle = .toolbar
    func add(_ title: String, _ symbol: String, _ view: some View) {
        let c = NSHostingController(rootView: view.formStyle(.grouped).frame(width: 500).fixedSize(horizontal: false, vertical: true))
        c.sizingOptions = .preferredContentSize
        c.title = title
        let item = NSTabViewItem(viewController: c)
        item.label = title
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        tabs.addTabViewItem(item)
    }
    add(L.general, "gearshape", GeneralPane(model: model))
    add(L.prompter, "rectangle.topthird.inset.filled", PrompterPane(model: model))
    add(L.voice, "mic", VoicePane(model: model))
    add(L.shortcuts, "keyboard", ShortcutsPane(model: model))
    let w = NSWindow(contentViewController: tabs)
    w.styleMask = [.titled, .closable, .miniaturizable]
    w.toolbarStyle = .preference
    w.isReleasedWhenClosed = false
    w.center()
    return w
}

private struct GeneralPane: View {
    @Bindable var model: AppModel
    @State private var launchAtLogin = LaunchAtLogin.isEnabled || LaunchAtLogin.needsApproval
    @State private var needsApproval = LaunchAtLogin.needsApproval
    @State private var problem: String?
    @State private var screens = NSScreen.screens

    var body: some View {
        Form {
            Section {
                Toggle(L.launchAtLogin, isOn: Binding(get: { launchAtLogin }, set: setLaunch))
                if needsApproval {
                    LabeledContent { Button(L.openSystemSettings) { LaunchAtLogin.openSystemSettings() } } label: { Text(L.launchNeedsApproval).foregroundStyle(.secondary) }
                }
                if let problem { Text(problem).foregroundStyle(.orange) }
                Toggle(L.showOnLaunch, isOn: $model.showOnLaunch)
            }
            Section {
                Picker(L.countdown, selection: $model.countdown) {
                    ForEach(Preferences.countdowns, id: \.self) { Text($0 == 0 ? L.off : L.seconds($0)).tag($0) }
                }
                Picker(L.display, selection: $model.display) {
                    Text(L.displayAutomatic).tag(String?.none)
                    ForEach(screens, id: \.self) { Text($0.localizedName).tag($0.uuid) }
                    if let d = model.display, !screens.contains(where: { $0.uuid == d }) { Text(L.displayAway).tag(String?.some(d)) }
                }
            } footer: { Text(L.displayNote).footnote() }
            Section(L.sharing) { Text(L.sharingNote).foregroundStyle(.secondary) }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in screens = NSScreen.screens }
    }

    private func setLaunch(_ on: Bool) {
        do { try LaunchAtLogin.set(on); problem = nil } catch { problem = error.localizedDescription }
        needsApproval = LaunchAtLogin.needsApproval
        launchAtLogin = LaunchAtLogin.isEnabled || needsApproval
    }
}

private struct PrompterPane: View {
    @Bindable var model: AppModel

    var body: some View {
        Form {
            Section { PrompterPreview(model: model).listRowInsets(EdgeInsets()) }
            Section {
                Picker(L.width, selection: $model.width) {
                    Text(L.small).tag(Preferences.Width.small)
                    Text(L.medium).tag(Preferences.Width.medium)
                    Text(L.large).tag(Preferences.Width.large)
                }
                .pickerStyle(.segmented)
                Picker(L.linesShown, selection: $model.lines) {
                    ForEach(Array(Preferences.linesRange), id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.segmented)
                LabeledContent(L.textSize) {
                    Slider(value: $model.fontSize, in: Preferences.fontRange, step: 1) { Text(L.textSize) }.labelsHidden()
                    Text(L.points(Int(model.fontSize))).monospacedDigit().frame(width: 44, alignment: .trailing)
                }
                LabeledContent(L.background) {
                    Slider(value: $model.opacity, in: Preferences.opacityRange) { Text(L.background) } minimumValueLabel: { Text(L.clearer) } maximumValueLabel: { Text(L.solid) }
                        .labelsHidden()
                }
            }
        }
    }
}

/// The overlay at a reduced size on a bright backdrop, using the current settings.
private struct PrompterPreview: View {
    let model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let lh = ceil(model.fontSize * 1.2), height = CGFloat(model.lines) * lh + 58
        let shape = NotchShape(width: model.width.points, height: height, radius: PrompterMetrics.radius, flare: PrompterMetrics.flare)
        LinearGradient(colors: [.blue, .purple, .orange], startPoint: .topLeading, endPoint: .bottomTrailing).opacity(0.75)
        .overlay(alignment: .top) {
            ZStack(alignment: .top) {
                shape.fill(.black.opacity(0.35 + 0.65 * model.opacity))
                VStack(spacing: 0) {
                    ForEach(0..<model.lines, id: \.self) { i in
                        Text(L.previewLines[i]).font(.system(size: model.fontSize, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.5)
                            .frame(height: lh).opacity([1, 0.55, 0.34, 0.22, 0.15][i])
                    }
                    ProgressBar(value: 0.38).padding(.top, 16)
                }
                .frame(width: PrompterMetrics.textWidth(model.width.points)).padding(.top, 14)
            }
            .foregroundStyle(.white)
            .frame(width: model.width.points + 40, height: height)
            .scaleEffect(0.6, anchor: .top)
        }
        .frame(height: 190)
        .clipped()
        .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: model.width)
        .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: model.lines)
        .accessibilityHidden(true)
    }
}

private struct VoicePane: View {
    @Bindable var model: AppModel

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $model.voice) { Text(L.followVoice); Text(L.followVoiceNote) }
                    .disabled(!VoiceFollower.isSupported)
                if !VoiceFollower.isSupported {
                    Text(L.voiceNeedsSystem).foregroundStyle(.secondary)
                } else if model.voice {
                    Picker(L.language, selection: $model.voiceLocale) {
                        Text(L.languageAutomatic).tag(String?.none)
                        ForEach(model.voiceFollower.languages, id: \.identifier) { Text($0.localizedName ?? $0.identifier).tag(String?.some($0.identifier)) }
                    }
                    HStack {
                        if model.voiceFollower.state == .ready { Label(L.voiceReady, systemImage: "checkmark.circle.fill").foregroundStyle(.green) } else { VoiceStatusText(model: model) }
                    }
                }
            } footer: { Text(L.voicePrivacy).footnote() }
        }
        .task { if model.voice, model.voiceFollower.state == .idle { model.voiceFollower.prepare(locale: model.voiceLocale) } }
    }
}

private struct ShortcutsPane: View {
    @Bindable var model: AppModel
    @State private var recording: HotKeyAction?
    @State private var problem: (action: HotKeyAction, text: String)?

    var body: some View {
        Form {
            Section {
                ForEach(HotKeyAction.allCases) { action in
                    LabeledContent {
                        ShortcutRecorder(key: model.hotKeys[action] ?? action.defaultKey, isRecording: recording == action,
                                         start: { problem = nil; model.suspendHotKeys(true); recording = action },
                                         finish: { finish(action, $0) })
                    } label: {
                        Text(action.title)
                        if let p = problem, p.action == action { Text(p.text).foregroundStyle(.orange) }
                        else if model.unavailableHotKeys.contains(action) { Text(L.shortcutTaken).foregroundStyle(.orange) }
                    }
                }
            } footer: {
                HStack(alignment: .top) {
                    Text(L.shortcutsNote).footnote()
                    Spacer()
                    Button(L.restoreDefaults) {
                        problem = nil
                        model.hotKeys = Dictionary(uniqueKeysWithValues: HotKeyAction.allCases.map { ($0, $0.defaultKey) })
                        model.checkHotKeys()
                    }
                }
            }
        }
        .onAppear { model.checkHotKeys() }
        .onDisappear { if recording != nil { recording = nil; model.suspendHotKeys(false) } }
    }

    private func finish(_ action: HotKeyAction, _ key: HotKey?) {
        recording = nil
        if let key {
            if !key.isUsable { problem = (action, L.shortcutNeedsModifier) }
            else if let other = HotKeyAction.allCases.first(where: { $0 != action && model.hotKeys[$0] == key }) { problem = (action, L.shortcutDuplicate(other.title)) }
            else { model.hotKeys[action] = key }
        }
        model.suspendHotKeys(false)
        model.checkHotKeys()
    }
}

extension HotKeyAction {
    var title: String {
        switch self {
        case .toggle: L.shortcutToggle
        case .pause: L.shortcutPause
        case .slower: L.slower
        case .faster: L.faster
        case .back: L.back
        case .forward: L.forward
        }
    }
}

/// Click, then press the new combination. Escape or clicking elsewhere leaves it as it was.
private struct ShortcutRecorder: View {
    let key: HotKey
    let isRecording: Bool
    let start: () -> Void
    let finish: (HotKey?) -> Void
    @State private var monitor: Any?
    @State private var isHovering = false

    var body: some View {
        Button { isRecording ? finish(nil) : start() } label: {
            Text(isRecording ? L.shortcutRecord : key.label).monospacedDigit().frame(minWidth: 110)
                .foregroundStyle(isRecording ? .secondary : .primary)
        }
        .onHover { isHovering = $0 }
        .accessibilityValue(key.label)
        .onChange(of: isRecording) { _, on in on ? listen() : stop() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in if isRecording { finish(nil) } }
        .onDisappear(perform: stop)
    }

    private func listen() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { event in
            if event.type == .leftMouseDown { finish(nil); return isHovering ? nil : event }      // a click elsewhere still does its job
            finish(event.keyCode == 53 && event.modifierFlags.intersection([.control, .option, .command]).isEmpty ? nil : HotKey(event: event))
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

private extension Text {
    func footnote() -> some View { font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading) }
}
