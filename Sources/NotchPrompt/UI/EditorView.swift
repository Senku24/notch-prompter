import SwiftUI

struct EditorView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var engine: PrompterEngine

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !model.tipDismissed { tip }

            Text("Script").font(.headline)
            TextEditor(text: $model.script)
                .font(.system(size: 14))
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .textBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(.quaternary))
                .overlay(alignment: .topLeading) {
                    if model.script.isEmpty {
                        Text("Paste or type your script here…")
                            .foregroundStyle(.tertiary).padding(.top, 14).padding(.leading, 12)
                            .allowsHitTesting(false)
                    }
                }

            HStack(spacing: 24) {
                HStack {
                    Text("Font size")
                    Slider(value: $model.fontSize, in: Preferences.fontRange, step: 1).frame(width: 130)
                    Text("\(Int(model.fontSize)) pt").monospacedDigit().foregroundStyle(.secondary)
                }
                HStack {
                    Text("Base speed")
                    Stepper(value: Binding(get: { engine.baseWPM },
                                           set: { engine.setBaseSpeed($0) }),
                            in: Speed.range, step: Speed.step) {
                        Text("\(engine.baseWPM) wpm").monospacedDigit()
                    }
                }
            }

            HStack {
                Text(summary).foregroundStyle(.secondary).font(.callout)
                Spacer()
                if let e = model.saveError { Text(e).foregroundStyle(.red).font(.callout) }
                Button(model.prompterVisible ? "Stop" : "Start") { model.togglePrompter() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!model.prompterVisible && !model.canStart)
                    .controlSize(.large)
            }
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 460)
    }

    private var summary: String {
        guard model.canStart else { return "Add some text to enable Start." }
        let mins = model.estimatedMinutes
        let t = mins < 1 ? "\(Int((mins * 60).rounded())) sec" : String(format: "%.1f min", mins)
        return "\(model.wordCount) words · about \(t) at \(engine.baseWPM) wpm"
    }

    private var tip: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "rectangle.on.rectangle").foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 4) {
                Text("Sharing tip").font(.subheadline.weight(.semibold))
                Text("Share your meeting window or a single app rather than the whole screen. The prompter asks macOS to exclude itself from capture, but do a test share first — some capture paths on newer macOS versions may still show it.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button("Got it") { model.tipDismissed = true }.controlSize(.small)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(.tint.opacity(0.1)))
    }
}
