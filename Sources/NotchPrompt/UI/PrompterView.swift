import SwiftUI

@MainActor
final class PrompterViewModel: ObservableObject {
    @Published var wrapped = WrappedScript(lines: [], lineHeight: 28)
    @Published var geometry: NotchGeometry
    @Published var fontSize: CGFloat = 22
    @Published var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    var onClose: () -> Void = {}

    init(geometry: NotchGeometry) { self.geometry = geometry }
}

enum PrompterMetrics {
    static let width: CGFloat = 340
    static let sideInset: CGFloat = 24
    static var textWidth: CGFloat { width - sideInset * 2 }
    static let visibleLines = 3
    static let topPad: CGFloat = 8
    static let controlsHeight: CGFloat = 26
    static let gap: CGFloat = 8
    static let bottomPad: CGFloat = 10
    static func bodyHeight(lineHeight: CGFloat) -> CGFloat {
        topPad + CGFloat(visibleLines) * lineHeight + gap + controlsHeight + bottomPad
    }
}

struct PrompterView: View {
    @ObservedObject var vm: PrompterViewModel
    @ObservedObject var engine: PrompterEngine

    var body: some View {
        let lh = vm.wrapped.lineHeight
        let body = PrompterMetrics.bodyHeight(lineHeight: lh)
        let g = vm.geometry
        ZStack(alignment: .top) {
            // The camera housing itself, so the panel reads as an extension of it.
            Rectangle().fill(.black).frame(width: g.notchWidth, height: g.notchHeight)

            VStack(spacing: 0) {
                Color.clear.frame(height: g.notchHeight)
                VStack(spacing: PrompterMetrics.gap) {
                    linesView(lineHeight: lh)
                        .contentShape(Rectangle())
                        .onTapGesture { engine.togglePause() }
                    controls
                }
                .padding(.top, PrompterMetrics.topPad)
                .padding(.bottom, PrompterMetrics.bottomPad)
                .frame(width: PrompterMetrics.width, height: body)
                .background(
                    UnevenRoundedRectangle(bottomLeadingRadius: 22, bottomTrailingRadius: 22).fill(.black))
            }
        }
        .frame(width: PrompterMetrics.width, height: g.notchHeight + body, alignment: .top)
        .preferredColorScheme(.dark)
    }

    // MARK: Lines

    private func linesView(lineHeight lh: CGFloat) -> some View {
        let lines = vm.wrapped.lines
        let pos = engine.displayLinePosition
        let offset = vm.reduceMotion ? floor(pos) : pos
        let base = Int(floor(offset))
        let frac = offset - Double(base)
        let alpha: [Double] = [0, 1, 0.5, 0.28, 0.12]   // index = slot + 1 (slot -1 is leaving)
        return VStack(spacing: 0) {
            ForEach(0..<(PrompterMetrics.visibleLines + 1), id: \.self) { slot in
                let idx = base + slot
                let text = idx < lines.count ? lines[idx].text : ""
                let o = alpha[slot + 1] * (1 - frac) + alpha[slot] * frac
                Text(text.isEmpty ? " " : text)
                    .font(Font(TextLayout.font(size: vm.fontSize)))
                    .foregroundStyle(.white)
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

    // MARK: Controls

    private var controls: some View {
        HStack(spacing: 10) {
            roundButton("minus", help: "Slower (−10 wpm)") { engine.adjustSpeed(by: -Speed.step) }
            Text("\(engine.baseWPM) wpm")
                .font(.system(size: 12, weight: .medium, design: .rounded).monospacedDigit())
                .foregroundStyle(.white.opacity(0.75))
                .frame(minWidth: 62)
            roundButton("plus", help: "Faster (+10 wpm)") { engine.adjustSpeed(by: Speed.step) }
            Spacer(minLength: 4)
            statusLabel
            if engine.phase == .finished {
                Button { engine.replay() } label: {
                    Label("Replay", systemImage: "arrow.counterclockwise").font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(.plain).foregroundStyle(.white)
            }
            roundButton("xmark", help: "Hide prompter") { vm.onClose() }
        }
        .padding(.horizontal, PrompterMetrics.sideInset)
        .frame(width: PrompterMetrics.width, height: PrompterMetrics.controlsHeight)
    }

    @ViewBuilder private var statusLabel: some View {
        if engine.phase == .finished {
            Text("Done").font(.system(size: 11)).foregroundStyle(.white.opacity(0.5))
        } else if engine.isPaused {
            Label("Paused", systemImage: "pause.fill").font(.system(size: 11)).foregroundStyle(.orange)
        } else if engine.isHovering {
            Text("½ speed").font(.system(size: 11)).foregroundStyle(.white.opacity(0.5))
        }
    }

    private func roundButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Circle().fill(.white.opacity(0.16)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
