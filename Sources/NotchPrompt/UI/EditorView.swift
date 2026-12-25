import SwiftUI
import UniformTypeIdentifiers

struct EditorView: View {
    let model: AppModel
    @State private var search = ""
    @State private var isImporting = false

    var body: some View {
        NavigationSplitView {
            ScriptList(model: model, search: search)
                .searchable(text: $search, placement: .sidebar, prompt: L.search)
                .frame(minWidth: 200)
                .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 320)
        } detail: {
            ScriptDetail(model: model, isImporting: $isImporting)
                .navigationTitle(L.appName)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button(L.importScript, systemImage: "square.and.arrow.down") { isImporting = true }.help(L.importScript)
                Button(L.newScript, systemImage: "square.and.pencil") { search = ""; model.addScript() }.help(L.newScript)
            }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.plainText, .markdown], allowsMultipleSelection: true) {
            if case .success(let urls) = $0 { model.importFiles(urls) }
        }
        .dropDestination(for: URL.self) { urls, _ in model.importFiles(urls); return true }
        .onReceive(NotificationCenter.default.publisher(for: .importScript)) { _ in isImporting = true }
        .safeAreaInset(edge: .bottom, spacing: 0) { Notices(model: model) }
        .frame(minWidth: 680, minHeight: 440)
    }
}

extension Notification.Name { static let importScript = Notification.Name("importScript") }
extension UTType { static let markdown = UTType(importedAs: "net.daringfireball.markdown", conformingTo: .plainText) }

private struct ScriptList: View {
    let model: AppModel
    let search: String

    private var scripts: [ScriptInfo] {
        search.isEmpty ? model.library.scripts : model.library.scripts.filter { model.matches($0, search) }
    }

    var body: some View {
        List(selection: Binding(get: { model.library.selected }, set: { if let id = $0 { model.select(id) } })) {
            ForEach(scripts) { script in
                ScriptRow(script: script, wpm: model.engine.baseWPM)
                    .contextMenu {
                        Button(L.duplicate) { model.duplicate(script.id) }
                        Button(L.delete, role: .destructive) { model.delete(script.id) }
                    }
            }
        }
        .onDeleteCommand { if let id = model.library.selected, scripts.contains(where: { $0.id == id }) { model.delete(id) } }      // never one the search hides
        .overlay { if scripts.isEmpty, !search.isEmpty { Text(L.noResults).foregroundStyle(.secondary) } }
    }
}

private struct ScriptRow: View {
    let script: ScriptInfo
    let wpm: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(script.title).lineLimit(1)
            Text("\(L.words(script.words)) · \(Theme.clock(Double(script.beats) * 60 / Double(wpm)))")
                .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

private struct ScriptDetail: View {
    @Bindable var model: AppModel
    @Binding var isImporting: Bool
    @FocusState private var isWriting: Bool

    var body: some View {
        if model.library.scripts.isEmpty {
            ContentUnavailableView {
                Label(L.noScripts, systemImage: "doc.plaintext")
            } description: { Text(L.noScriptsDetail) } actions: {
                Button(L.newScript) { model.addScript(); isWriting = true }.buttonStyle(.borderedProminent)
                Button(L.importScript) { isImporting = true }
            }
        } else if model.isUnreadable {
            ContentUnavailableView(L.unreadable, systemImage: "exclamationmark.triangle", description: Text(L.unreadableDetail))
        } else {
            VStack(alignment: .leading, spacing: 0) {
                TextField(L.titleField, text: Binding(get: { model.selected?.name ?? "" }, set: { model.rename($0) }),
                          prompt: Text(model.selected?.title ?? L.untitled))
                    .textFieldStyle(.plain)
                    .font(.title2.weight(.semibold))
                    .padding(.horizontal, 24).padding(.top, 18).padding(.bottom, 8)
                TextEditor(text: $model.text)
                    .font(.system(size: 15)).lineSpacing(5)
                    .scrollContentBackground(.hidden)
                    .focused($isWriting)
                    .padding(.horizontal, 19)
                    .overlay(alignment: .topLeading) {
                        if model.text.isEmpty {
                            Text(L.editorPlaceholder).font(.system(size: 15)).foregroundStyle(.tertiary)
                                .padding(.leading, 24).allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    .accessibilityLabel(L.scriptText)
                Divider()
                ReadingBar(model: model)
            }
            .background(Color(nsColor: .textBackgroundColor))
            .onAppear { isWriting = true }
        }
    }
}

/// Pace on the left, the one thing to do next on the right.
private struct ReadingBar: View {
    let model: AppModel
    @State private var paceByLength = false

    private enum Pace: Hashable { case speed, length, voice }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            bar(detailed: true)
            bar(detailed: false)
        }
        .controlSize(.large)
        .lineLimit(1)
        .padding(.horizontal, 20).padding(.vertical, 12)
    }

    private func bar(detailed: Bool) -> some View {
        HStack(spacing: 12) {
            Picker(L.pace, selection: Binding(
                get: { model.voice ? Pace.voice : paceByLength ? .length : .speed },
                set: { paceByLength = $0 == .length; if model.voice != ($0 == .voice) { model.voice = $0 == .voice } })) {
                Text(L.speed).tag(Pace.speed)
                Text(L.length).tag(Pace.length)
                Text(L.voice).tag(Pace.voice).disabled(!VoiceFollower.isSupported)
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize()
            .help(VoiceFollower.isSupported ? L.pace : L.voiceNeedsSystem)
            pace(detailed).monospacedDigit().fixedSize(horizontal: !model.voice, vertical: false)
            Spacer(minLength: 12)
            if model.engine.canResume, !model.prompterVisible {
                if detailed { Text(L.pausedAt(Int(model.engine.fraction * 100))).foregroundStyle(.secondary).monospacedDigit().fixedSize() }
                Button(L.startOver) { model.engine.load(position: 0); model.togglePrompter() }
            }
            Button(model.prompterVisible ? L.minimize : model.engine.canResume ? L.resume : L.start) { model.togglePrompter() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!model.canStart)
                .fixedSize()
        }
    }

    @ViewBuilder private func pace(_ detailed: Bool) -> some View {
        if model.voice {
            VoiceStatusText(model: model)
        } else if paceByLength {
            // Up to what the slowest and the fastest speed can do for this script.
            Stepper(label: { Text(Theme.clock(model.length)) },
                    onIncrement: model.engine.baseWPM > Speed.range.lowerBound ? { model.stepLength(longer: true) } : nil,
                    onDecrement: model.engine.baseWPM < Speed.range.upperBound ? { model.stepLength(longer: false) } : nil)
            if detailed { Text(L.wpm(model.engine.baseWPM)).foregroundStyle(.secondary) }
        } else {
            Stepper(value: Binding(get: { model.engine.baseWPM }, set: { model.setSpeed($0) }), in: Speed.range, step: Speed.step) {
                Text(L.wpm(model.engine.baseWPM))
            }
            if detailed { Text(Theme.clock(model.length)).foregroundStyle(.secondary) }
        }
    }
}

/// One line on whether voice following can be used, with the way out when it can't.
struct VoiceStatusText: View {
    let model: AppModel

    var body: some View {
        switch model.voiceFollower.state {
        case .needsNewerSystem: Text(L.voiceNeedsSystem).foregroundStyle(.secondary)
        case .unsupportedLanguage: Text(L.voiceUnsupported).foregroundStyle(.orange)
        case .microphoneDenied:
            Text(L.voiceDenied).foregroundStyle(.orange)
            Button(L.openSystemSettings) {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!)
            }
        case .nothingToRead: Text(L.voiceNothingToRead).foregroundStyle(.orange)
        case .preparing: Text(L.voicePreparing).foregroundStyle(.secondary)
        case .downloading(let f): Text(L.voiceDownloading(Int(f * 100))).foregroundStyle(.secondary)
        case .failed(let reason): Text(reason).foregroundStyle(.orange).help(reason)
        case .idle, .ready, .listening: Text(L.paceVoiceNote).foregroundStyle(.secondary)
        }
    }
}

/// Undo for a deleted script, and anything that went wrong.
private struct Notices: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            if model.library.needsMigration, !model.hidesMigrationNotice {
                row(L.migrationFailed, symbol: "exclamationmark.triangle.fill", tint: .orange) { Button(L.close) { model.hidesMigrationNotice = true } }
            }
            if let problem = model.problem {
                row(problem, symbol: "exclamationmark.triangle.fill", tint: .orange) { Button(L.close) { model.dismissProblem() } }
            }
            if let removed = model.removed {
                row(L.deleted(removed.info.title), symbol: "trash", tint: .secondary) { Button(L.undo) { model.undoDelete() } }
            }
        }
        .animation(.easeOut(duration: 0.2), value: model.removed?.info.id)
    }

    private func row(_ text: String, symbol: String, tint: Color, @ViewBuilder action: () -> some View) -> some View {
        HStack {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(text).lineLimit(2)
            Spacer()
            action()
        }
        .padding(.horizontal, 20).padding(.vertical, 8)
        .background(.bar)
    }
}
