import SwiftUI

@MainActor
final class PrompterViewModel: ObservableObject {
    @Published var wrapped = WrappedScript(lines: [], lineHeight: 28)
    @Published var geometry: NotchGeometry
    @Published var fontSize: CGFloat = 22
    @Published var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    /// Content fades in after the shell pops out, and out before it tucks back into the notch.
    @Published var contentOpacity: Double = 0
    var onMinimize: () -> Void = {}
    var onEdit: () -> Void = {}

    init(geometry: NotchGeometry) { self.geometry = geometry }
}

enum PrompterMetrics {
    static let width: CGFloat = 480
    static let hoverGrowX: CGFloat = 48      // total extra width while hovered
    static let hoverGrowY: CGFloat = 10      // extra height while hovered (text stays put)
    static let textWidth: CGFloat = 340
    static let visibleLines = 3
    static let topPad: CGFloat = 8
    static let controlsHeight: CGFloat = 26
    static let gap: CGFloat = 8
    static let bottomPad: CGFloat = 12
    static func bodyHeight(lineHeight: CGFloat) -> CGFloat {
        topPad + CGFloat(visibleLines) * lineHeight + gap + controlsHeight + bottomPad
    }
}

/// Behind-window blur so the body is translucent but still legible over any content.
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

enum Theme {
    /// Glass: lower = more transparent.
    static let glassTint = 0.16
    static let blurOpacity = 0.85
    static let glow = Color(red: 0.35, green: 0.85, blue: 1.0)
    static let readingTop = Color.white
    static let readingBottom = Color(red: 0.80, green: 0.96, blue: 1.0)
    static let barGradient = LinearGradient(
        colors: [Color(red: 0.35, green: 0.85, blue: 1.0), Color(red: 0.65, green: 0.55, blue: 1.0),
                 Color(red: 1.0, green: 0.45, blue: 0.75)],
        startPoint: .leading, endPoint: .trailing)
}

struct PrompterView: View {
    @ObservedObject var vm: PrompterViewModel
    @ObservedObject var engine: PrompterEngine

    var body: some View {
        let lh = vm.wrapped.lineHeight
        let body = PrompterMetrics.bodyHeight(lineHeight: lh)
        let g = vm.geometry
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30)
        ZStack(alignment: .top) {
            // Translucent glass that wraps the notch and the bar area beside it.
            ZStack {
                VisualEffectBlur().opacity(Theme.blurOpacity)
                Color.black.opacity(Theme.glassTint)
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.10), lineWidth: 0.5))

            // The housing itself, opaque so it merges with the hardware.
            if g.hasNotch {
                Rectangle().fill(.black).frame(width: g.notchWidth, height: g.headerHeight)
            }

            VStack(spacing: 0) {
                header(g)
                VStack(spacing: PrompterMetrics.gap) {
                    linesView(lineHeight: lh)
                        .contentShape(Rectangle())
                        .onTapGesture { engine.togglePause() }
                    footer
                }
                .padding(.top, PrompterMetrics.topPad)
                .frame(width: PrompterMetrics.width, height: body, alignment: .top)
            }
            .frame(width: PrompterMetrics.width, height: g.headerHeight + body, alignment: .top)
            .opacity(vm.contentOpacity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .preferredColorScheme(.dark)
    }

    /// Buttons live in the "ears" beside the notch: edit on the left, minimize on the right.
    private func header(_ g: NotchGeometry) -> some View {
        HStack(spacing: 0) {
            glassButton("square.and.pencil", help: "Back to editing", size: 24) { vm.onEdit() }
            Spacer(minLength: g.hasNotch ? g.notchWidth + 24 : 0)
            glassButton("minus", help: "Minimize into the notch", size: 24) { vm.onMinimize() }
        }
        .padding(.horizontal, 26)
        .frame(width: PrompterMetrics.width, height: g.headerHeight)
        .opacity(engine.isHovering ? 1 : 0.55)
        .animation(.easeOut(duration: 0.15), value: engine.isHovering)
    }

    // MARK: Lines

    private func linesView(lineHeight lh: CGFloat) -> some View {
        let lines = vm.wrapped.lines
        let pos = engine.displayLinePosition
        let offset = vm.reduceMotion ? floor(pos) : pos
        let base = Int(floor(offset))
        let frac = offset - Double(base)
        let alpha: [Double] = [0, 1, 0.42, 0.2, 0.08]   // index = slot + 1 (slot -1 is leaving)
        return VStack(spacing: 0) {
            ForEach(0..<(PrompterMetrics.visibleLines + 1), id: \.self) { slot in
                let idx = base + slot
                let text = idx < lines.count ? lines[idx].text : ""
                let o = alpha[slot + 1] * (1 - frac) + alpha[slot] * frac
                let reading = max(0, (slot == 0 ? 1 - frac : (slot == 1 ? frac : 0)))
                Text(text.isEmpty ? " " : text)
                    .font(Font(TextLayout.font(size: vm.fontSize)))
                    .foregroundStyle(LinearGradient(colors: [Theme.readingTop, Theme.readingBottom],
                                                    startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black.opacity(0.55), radius: 2.5, y: 1)      // legibility over bright content
                    .shadow(color: Theme.glow.opacity(0.55 * reading), radius: 7)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .frame(width: PrompterMetrics.textWidth, height: lh)
                    .opacity(o)
            }
        }
        .offset(y: CGFloat(-frac) * lh)
        .frame(width: PrompterMetrics.textWidth, height: CGFloat(PrompterMetrics.visibleLines) * lh, alignment: .top)
        .clipped()
        .accessibilityLabel("Teleprompter text")
    }

    // MARK: Footer (progress at rest, controls on hover, countdown at the end)

    @ViewBuilder private var footer: some View {
        Group {
            if engine.phase == .finished {
                finishedRow
            } else {
                ZStack {
                    restingRow.opacity(engine.isHovering ? 0 : 1)
                    controls.opacity(engine.isHovering ? 1 : 0).allowsHitTesting(engine.isHovering)
                }
            }
        }
        .animation(.easeOut(duration: 0.15), value: engine.isHovering)
        .frame(width: PrompterMetrics.width, height: PrompterMetrics.controlsHeight)
    }

    private var rowInset: CGFloat { (PrompterMetrics.width - PrompterMetrics.textWidth) / 2 }

    private var restingRow: some View {
        let total = max(engine.totalWeight, 1)
        let f = min(max(engine.progress / total, 0), 1)
        return HStack(spacing: 10) {
            statusGlyph
            progressBar(f)
            Text("\(engine.baseWPM)")
                .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white.opacity(0.4))
        }
        .padding(.horizontal, rowInset)
    }

    private func progressBar(_ f: Double) -> some View {
        Capsule().fill(.white.opacity(0.12)).frame(height: 3)
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    Capsule().fill(Theme.barGradient).frame(width: max(3, geo.size.width * f))
                }
            }
    }

    /// Script finished: a draining 5 s timer with a pause button; pausing keeps the overlay open.
    private var finishedRow: some View {
        HStack(spacing: 10) {
            if let r = engine.closeRemaining {
                Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.glow)
                progressBar(r / Speed.autoCloseDelay)
                Text("\(Int(r.rounded(.up)))s")
                    .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.7)).frame(minWidth: 22, alignment: .trailing)
                glassButton("pause.fill", help: "Keep open", size: 22) { engine.holdOpen() }
            } else {
                Label("Done", systemImage: "checkmark")
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.glow)
                Spacer()
                replayButton
            }
        }
        .padding(.horizontal, rowInset)
    }

    private var controls: some View {
        HStack(spacing: 10) {
            glassButton("minus", help: "Slower (−10 wpm)", size: 22) { engine.adjustSpeed(by: -Speed.step) }
            Text("\(engine.baseWPM) wpm")
                .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white.opacity(0.85))
                .frame(minWidth: 62)
            glassButton("plus", help: "Faster (+10 wpm)", size: 22) { engine.adjustSpeed(by: Speed.step) }
            Spacer(minLength: 4)
            if engine.isPaused { Text("Paused").font(.system(size: 11, weight: .semibold)).foregroundStyle(.orange) }
            else { Text("½ speed").font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.glow.opacity(0.9)) }
        }
        .padding(.horizontal, rowInset)
    }

    @ViewBuilder private var statusGlyph: some View {
        if engine.isPaused {
            Image(systemName: "pause.fill").font(.system(size: 9, weight: .bold)).foregroundStyle(.orange)
        } else {
            Image(systemName: "play.fill").font(.system(size: 8)).foregroundStyle(.white.opacity(0.35))
        }
    }

    private var replayButton: some View {
        Button { engine.replay() } label: {
            Label("Replay", systemImage: "arrow.counterclockwise")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.glow)
        }
        .buttonStyle(.plain)
    }

    private func glassButton(_ symbol: String, help: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white.opacity(0.9))
                .frame(width: size, height: size)
                .background(Circle().fill(.white.opacity(0.12)))
                .overlay(Circle().strokeBorder(.white.opacity(0.12), lineWidth: 0.5))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
