import AppKit
import Observation
import SwiftUI

enum PrompterMetrics {
    static let sideInset: CGFloat = 56
    static let hoverGrow = CGSize(width: 24, height: 6)
    static let topPad: CGFloat = 8
    static let footerHeight: CGFloat = 26
    static let gap: CGFloat = 8
    static let bottomPad: CGFloat = 12
    static let radius: CGFloat = 28
    static let flare: CGFloat = 10
    /// Room around the shell inside its window for the flares, hover growth and shadow.
    static let margin = CGSize(width: 36, height: 34)

    static func textWidth(_ width: CGFloat) -> CGFloat { width - 2 * sideInset }
    static func bodyHeight(lines: Int, lineHeight: CGFloat) -> CGFloat {
        topPad + CGFloat(lines) * lineHeight + gap + footerHeight + bottomPad
    }
}

enum Theme {
    static let glow = Color(red: 0.35, green: 0.85, blue: 1.0)
    static let gradient = LinearGradient(
        colors: [Color(red: 0.35, green: 0.85, blue: 1.0), Color(red: 0.65, green: 0.55, blue: 1.0), Color(red: 1.0, green: 0.45, blue: 0.75)],
        startPoint: .leading, endPoint: .trailing)

    static func clock(_ seconds: Double) -> String {
        let s = Int(seconds.rounded(.up))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// What the overlay is showing right now. The controller writes it, the view draws it.
@MainActor @Observable
final class PrompterState {
    var geometry: NotchGeometry
    var wrapped = WrappedScript(lines: [], lineHeight: 28)
    /// Out of the notch, or tucked into it.
    var isOpen = false
    var showsContent = false
    /// Which line is in the reading slot; fractional while lines change over.
    var position: Double = 0
    var fraction: Double = 0
    var secondsLeft = 0
    var closesIn = 0
    /// While following a voice: the line being read and how many of its words were heard.
    var spokenLine = 0
    var spokenWords = 0
    var isHovering = false
    /// The light along the shell's edge: how far it is drawn, and how visible it is.
    var edge: CGFloat = 0
    var edgeOpacity: Double = 0
    /// A short confirmation for changes made with the keyboard.
    var flash: String?
    var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

    init(geometry: NotchGeometry) { self.geometry = geometry }
}

/// Everything the overlay's controls can ask for.
struct PrompterActions {
    var edit, minimize, tapText, togglePause, slower, faster, back, forward, startOver, keepOpen, useTimer: () -> Void
}

struct PrompterView: View {
    let model: AppModel
    let state: PrompterState
    let actions: PrompterActions

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let g = state.geometry, width = model.width.points
        let body = PrompterMetrics.bodyHeight(lines: model.lines, lineHeight: state.wrapped.lineHeight)
        shell(resting: CGSize(width: width, height: g.headerHeight + body)) {
            VStack(spacing: 0) {
                PrompterHeader(title: g.hasNotch ? nil : model.selected?.title, geometry: g, isHovering: state.isHovering, actions: actions)
                PrompterText(model: model, state: state, tap: actions.tapText)
                    .padding(.top, PrompterMetrics.topPad)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: actions.tapText)
                PrompterFooter(model: model, state: state, actions: actions)
                    .frame(width: PrompterMetrics.textWidth(width), height: PrompterMetrics.footerHeight)
                    .padding(.top, PrompterMetrics.gap)
            }
            .frame(width: width, height: g.headerHeight + body, alignment: .top)
            .opacity(state.showsContent ? 1 : 0)
        }
        .environment(\.colorScheme, .dark)
    }

    private func shell(resting: CGSize, @ViewBuilder content: () -> some View) -> some View {
        let g = state.geometry, solid = reduceTransparency || contrast == .increased
        let grow = state.isHovering && !state.reduceMotion ? PrompterMetrics.hoverGrow : .zero
        let open = CGSize(width: resting.width + grow.width, height: resting.height + grow.height)
        let still = state.reduceMotion        // with Reduce Motion the shell only fades
        let size = state.isOpen || still ? open : g.tucked
        let shape = NotchShape(width: size.width, height: size.height,
                               radius: state.isOpen || still ? PrompterMetrics.radius : 9, flare: state.isOpen || still ? PrompterMetrics.flare : 4)
        // Black where it meets the hardware, clearing into the chosen see-through amount below.
        let header = g.headerHeight / max(resting.height, 1)
        return ZStack(alignment: .top) {
            ZStack {
                if !solid { VisualEffectBlur() }
                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: header),
                                       .init(color: .black.opacity(solid ? 1 : model.opacity), location: min(header + 0.22, 1))],
                               startPoint: .top, endPoint: .bottom)
            }
            .frame(height: resting.height + PrompterMetrics.hoverGrow.height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .clipShape(shape)
        .overlay {
            ShellEdge(shape: shape, drawn: state.edge, light: state.edgeOpacity, outline: state.isOpen ? 1 : 0)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
        .compositingGroup()
        .opacity(state.isOpen || !still ? 1 : 0)
    }
}

/// The hairline around the shell, and the light that runs along it to show time: drawn in by the countdown, drained at the end.
private struct ShellEdge: View, Animatable {
    var shape: NotchShape
    var drawn: CGFloat
    var light: Double
    var outline: Double

    @Environment(\.colorSchemeContrast) private var contrast

    var animatableData: AnimatablePair<NotchShape.AnimatableData, AnimatablePair<Double, Double>> {
        get { .init(shape.animatableData, .init(light, outline)) }
        set { shape.animatableData = newValue.first; light = newValue.second.first; outline = newValue.second.second }
    }

    var body: some View {
        var line = shape
        line.outlineOnly = true
        let strong = contrast == .increased
        return ZStack {
            line.stroke(.white.opacity(strong ? 0.7 : 0.1), lineWidth: strong ? 1.5 : 0.5).opacity(outline)
            line.trim(from: 0.5 - drawn / 2, to: 0.5 + drawn / 2)
                .stroke(strong ? AnyShapeStyle(.white) : AnyShapeStyle(Theme.gradient), style: .init(lineWidth: 2, lineCap: .round))
                .opacity(light)
        }
    }
}

/// Behind-window blur, so the surface stays legible over any content.
struct VisualEffectBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .hudWindow
        v.blendingMode = .behindWindow
        v.state = .active
        v.appearance = NSAppearance(named: .vibrantDark)
        return v
    }
    func updateNSView(_ v: NSVisualEffectView, context: Context) {}
}

// MARK: - Header

/// The ears beside the notch: back to editing on the left, minimize on the right.
private struct PrompterHeader: View {
    let title: String?
    let geometry: NotchGeometry
    let isHovering: Bool
    let actions: PrompterActions

    var body: some View {
        HStack(spacing: 10) {
            RoundButton(symbol: "square.and.pencil", label: L.editScript, action: actions.edit)
            Spacer(minLength: geometry.hasNotch ? geometry.notchWidth + 16 : 0)
            RoundButton(symbol: "minus", label: L.minimize, action: actions.minimize)
        }
        .overlay {
            if let title {
                Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1).truncationMode(.tail).padding(.horizontal, 40)
            }
        }
        .padding(.horizontal, 22)
        .frame(height: geometry.headerHeight)
        .opacity(isHovering ? 1 : 0.6)
        .animation(.easeOut(duration: 0.15), value: isHovering)
    }
}

// MARK: - Text

/// The reading area. Lines are placed by how far they are from the reading slot, so a change-over is one steady movement.
private struct PrompterText: View {
    let model: AppModel
    let state: PrompterState
    let tap: () -> Void

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let lh = state.wrapped.lineHeight, count = model.lines, position = state.position, lines = state.wrapped.lines
        let counting = model.engine.phase == .countdown
        let first = Int(position.rounded(.down))
        let last = min(first + count, lines.count - 1)
        ZStack(alignment: .top) {
            ForEach(Array(stride(from: first, through: last, by: 1)), id: \.self) { i in
                let distance = Double(i) - position
                line(i, lines[i])
                    .font(Font(TextLayout.font(size: model.fontSize)))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                    .shadow(color: Theme.glow.opacity(contrast == .increased ? 0 : 0.45 * max(0, 1 - abs(distance))), radius: 7)
                    .frame(height: lh)
                    .opacity(opacity(distance, count) * (counting && i > first ? 0 : 1))
                    .offset(y: distance * lh)
            }
            if counting, count > 1 {
                Text("\(model.engine.countdown)")
                    .font(.system(size: min(44, CGFloat(count - 1) * lh * 0.78), weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(contrast == .increased ? AnyShapeStyle(.white) : AnyShapeStyle(Theme.glow))
                    .id(model.engine.countdown)
                    .transition(.opacity)
                    .frame(height: CGFloat(count - 1) * lh)
                    .offset(y: lh)
            }
        }
        .animation(.easeOut(duration: 0.2), value: model.engine.countdown)
        .foregroundStyle(.white)
        .frame(width: PrompterMetrics.textWidth(model.width.points), height: CGFloat(count) * lh, alignment: .top)
        // Lines leaving at the top dissolve instead of being cut off.
        .mask(alignment: .bottom) {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: PrompterMetrics.topPad)
                Rectangle()
            }
            .padding(.top, -PrompterMetrics.topPad).padding(.horizontal, -12)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L.scriptText)
        .accessibilityValue((counting ? L.startsIn(model.engine.countdown) + ". " : "") + (lines.indices.contains(first) ? lines[first].text : ""))
        .accessibilityHint(counting ? L.clickToStart : L.clickPauses)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, tap)
    }

    /// Bright in the reading slot, stepping down below it, gone above it.
    private func opacity(_ d: Double, _ count: Int) -> Double {
        if d < 0 { return max(0, 1 + d) }
        let steps = contrast == .increased ? [1, 0.8, 0.75, 0.7, 0.7] : [1, 0.55, 0.34, 0.22, 0.15]
        let i = min(Int(d), steps.count - 1), j = min(i + 1, steps.count - 1)
        let base = steps[i] + (steps[j] - steps[i]) * (d - Double(i))
        return base * min(1, max(0, Double(count) - d))       // the newest line fades in at the bottom
    }

    /// While following a voice, words already spoken step back, so the next word is always easy to find.
    private func line(_ i: Int, _ line: WrappedLine) -> Text {
        guard model.engine.followsVoice, i == state.spokenLine, state.spokenWords > 0 else { return Text(line.text) }
        let words = line.text.split(whereSeparator: \.isWhitespace)
        let next = state.spokenWords < words.count ? words[state.spokenWords].startIndex : line.text.endIndex
        return Text(line.text[..<next]).foregroundStyle(.white.opacity(0.45)) + Text(line.text[next...])
    }
}

// MARK: - Footer

private struct PrompterFooter: View {
    let model: AppModel
    let state: PrompterState
    let actions: PrompterActions

    private enum Mode: Hashable { case countdown, scrubbing, flash(String), voiceProblem(String), paused, finished, held, controls, reading }

    private var mode: Mode {
        let e = model.engine
        switch e.phase {
        case .countdown: return .countdown
        case .finished: return e.autoCloseHeld ? .held : .finished
        case .idle: return .reading
        case .running:
            if e.isScrubbing { return .scrubbing }
            if let f = state.flash { return .flash(f) }
            if e.isPaused { return .paused }
            if e.followsVoice, model.voiceFollower.state.isProblem { return .voiceProblem(voiceProblem) }
            return state.isHovering ? .controls : .reading
        }
    }

    private var voiceProblem: String {
        switch model.voiceFollower.state {
        case .microphoneDenied: L.voiceDeniedShort
        case .nothingToRead: L.voiceNothingShort
        default: L.voiceFailedShort
        }
    }

    var body: some View {
        ZStack {
            content.id(mode).transition(.opacity)
        }
        .font(.system(size: 11, weight: .medium).monospacedDigit())
        .foregroundStyle(.white.opacity(0.75))
        .animation(.easeOut(duration: 0.15), value: mode)
    }

    @ViewBuilder private var content: some View {
        let e = model.engine
        switch mode {
        case .countdown:
            HStack { Text(L.clickToStart); Spacer(); pace }
        case .scrubbing:
            HStack(spacing: 10) {
                Image(systemName: "arrow.up.and.down").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.glow)
                Text(L.line(Int(state.position.rounded()) + 1, of: max(state.wrapped.lines.count, 1)))
                ProgressBar(value: state.fraction)
            }
        case .flash(let text):
            HStack(spacing: 10) { Text(text).foregroundStyle(.white); ProgressBar(value: state.fraction) }
        case .voiceProblem(let text):
            HStack(spacing: 8) {
                Label(text, systemImage: "mic.slash.fill").foregroundStyle(.orange).lineLimit(1)
                Spacer()
                PillButton(title: L.useTimer, prominent: true, action: actions.useTimer)
            }
        case .paused:
            HStack(spacing: 8) {
                Label(L.paused, systemImage: "pause.fill").foregroundStyle(.orange)
                Spacer()
                PillButton(title: L.startOver, action: actions.startOver)
                PillButton(title: L.resume, prominent: true, action: actions.togglePause)
            }
        case .finished:
            HStack(spacing: 8) {
                Label(L.closesIn(state.closesIn), systemImage: "checkmark").foregroundStyle(Theme.glow)
                Spacer()
                PillButton(title: L.keepOpen, action: actions.keepOpen)
                PillButton(title: L.replay, prominent: true, action: actions.startOver)
            }
        case .held:
            HStack(spacing: 8) {
                Label(L.done, systemImage: "checkmark").foregroundStyle(Theme.glow)
                Spacer()
                PillButton(title: L.close, action: actions.minimize)
                PillButton(title: L.replay, prominent: true, action: actions.startOver)
            }
        case .controls:
            HStack(spacing: 8) {
                if e.followsVoice { voiceStatus } else {
                    RoundButton(symbol: "minus", label: L.slower, action: actions.slower)
                    Text(L.wpm(e.baseWPM)).foregroundStyle(.white).frame(minWidth: 52)
                    RoundButton(symbol: "plus", label: L.faster, action: actions.faster)
                }
                Spacer(minLength: 0)
                if !e.followsVoice { Text(L.halfSpeed).foregroundStyle(Theme.glow) }
                Spacer(minLength: 0)
                RoundButton(symbol: "chevron.up", label: L.back, action: actions.back)
                RoundButton(symbol: "pause.fill", label: L.pause, action: actions.togglePause)
                RoundButton(symbol: "chevron.down", label: L.forward, action: actions.forward)
            }
        case .reading:
            HStack(spacing: 10) {
                if e.followsVoice { voiceStatus }
                ProgressBar(value: state.fraction)
                if !e.followsVoice { Text(L.timeLeft(Theme.clock(Double(state.secondsLeft)))).foregroundStyle(.white.opacity(0.6)) }
            }
        }
    }

    @ViewBuilder private var pace: some View {
        if model.engine.followsVoice { voiceStatus } else { Text(L.wpm(model.engine.baseWPM)) }
    }

    @ViewBuilder private var voiceStatus: some View {
        switch model.voiceFollower.state {
        case .listening: Label(L.listening, systemImage: "mic.fill").foregroundStyle(Theme.glow)
        case .downloading(let f): Label(L.voiceDownloading(Int(f * 100)), systemImage: "arrow.down.circle")
        case let s where s.isProblem: Label(voiceProblem, systemImage: "mic.slash.fill").foregroundStyle(.orange)
        default: Label(L.voicePreparing, systemImage: "mic")
        }
    }
}

struct ProgressBar: View {
    let value: Double
    var body: some View {
        Capsule().fill(.white.opacity(0.16))
            .overlay(alignment: .leading) {
                Capsule().fill(Theme.gradient).mask(alignment: .leading) { Rectangle().scaleEffect(x: value, anchor: .leading) }
            }
            .frame(height: 3)
            .accessibilityRepresentation { ProgressView(value: min(max(value, 0), 1)) }
    }
}

// MARK: - Controls

private struct RoundButton: View {
    let symbol: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(label, systemImage: symbol, action: action)
            .labelStyle(.iconOnly)
            .buttonStyle(OverlayButtonStyle(shape: Circle(), width: 24))
            .help(label)
    }
}

private struct PillButton: View {
    let title: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(title, action: action).buttonStyle(OverlayButtonStyle(shape: Capsule(), prominent: prominent))
    }
}

private struct OverlayButtonStyle<S: Shape>: ButtonStyle {
    let shape: S
    var width: CGFloat?
    var prominent = false
    @State private var isHovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: width == nil ? 11 : 10, weight: .bold))
            .foregroundStyle(prominent ? .black : .white)
            .padding(.horizontal, width == nil ? 11 : 0)
            .frame(width: width, height: 24)
            .background(shape.fill(prominent ? AnyShapeStyle(Theme.glow) : AnyShapeStyle(.white.opacity(isHovering ? 0.28 : 0.15))))
            .brightness(prominent && isHovering ? 0.12 : 0)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.12), value: isHovering)
            .contentShape(shape)
            .onHover { isHovering = $0 }
    }
}
