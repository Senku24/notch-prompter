import SwiftUI

/// First run: "Look up", three things to try on the real prompter, then a script of one's own.
struct WelcomeView: View {
    static let size = CGSize(width: 560, height: 430)

    @Bindable var model: AppModel
    let tour: Tour
    let write: () -> Void
    let practice: () -> Void
    let skip: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Spotlight(isLit: tour.stage != .opening)
            switch tour.stage {
            case .opening: opening.transition(change)
            case .step(let n): step(n).id(n).transition(change)
            case .ending: ending.transition(change)
            }
            if tour.stage == .ending, !reduceMotion { CueCards().allowsHitTesting(false).accessibilityHidden(true) }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .ignoresSafeArea()
        .foregroundStyle(.white)
        .tint(Theme.glow)
        .environment(\.colorScheme, .dark)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.45, dampingFraction: 0.82), value: tour.stage)
        .onChange(of: tour.stage) { announce() }
        .onChange(of: tour.isDone) { if tour.isDone, case .step(let n) = tour.stage { AccessibilityNotification.Announcement(L.tourSteps[n].done).post() } }
    }

    private var change: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .offset(y: 26).combined(with: .opacity), removal: .offset(y: -18).combined(with: .opacity))
    }

    private func announce() {
        switch tour.stage {
        case .opening: break
        case .step(let n): AccessibilityNotification.Announcement("\(L.tourSteps[n].ask). \(detail(n))").post()
        case .ending: AccessibilityNotification.Announcement("\(L.tourEndTitle) \(L.tourEndBody)").post()
        }
    }

    // MARK: Look up

    private var opening: some View {
        VStack(spacing: 14) {
            Rising()
            Text(L.tourTitle).font(.system(size: 84, weight: .black).width(.condensed)).accessibilityAddTraits(.isHeader)
            Text(L.tourBody).font(.title3).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center).frame(maxWidth: 340)
            Button(L.tourStart, action: tour.begin).buttonStyle(GlowButtonStyle(isLarge: true)).keyboardShortcut(.defaultAction).padding(.top, 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottom) { footer { EmptyView() } }
    }

    // MARK: One thing at a time

    private func detail(_ n: Int) -> String { L.tourSteps[n].detail.replacingOccurrences(of: "{keys}", with: tour.keys.joined()) }

    private func step(_ n: Int) -> some View {
        VStack(spacing: 16) {
            ZStack {
                if tour.isDone {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 76)).foregroundStyle(.black, Theme.glow)
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.3).combined(with: .opacity))
                } else {
                    switch Tour.asks[n] {
                    case .pause: Clicking()
                    case .scroll: Scrolling()
                    case .hide: Pressing(keys: tour.keys)
                    }
                }
            }
            .frame(height: 104).accessibilityHidden(true)
            Text(tour.isDone ? L.tourSteps[n].done : L.tourSteps[n].ask)
                .font(.system(size: 40, weight: .heavy).width(.condensed)).multilineTextAlignment(.center)
                .contentTransition(.opacity).accessibilityAddTraits(.isHeader)
            Text(detail(n)).font(.title3).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center).frame(maxWidth: 380)
                .opacity(tour.isDone ? 0 : 1)
        }
        .padding(.bottom, 26)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.35, dampingFraction: 0.6), value: tour.isDone)
        .overlay(alignment: .top) { progress(n).padding(.top, 34) }
        .overlay(alignment: .bottom) {
            footer {
                if !tour.model.prompterVisible { Button(L.tourComeBack) { tour.controller.show() } }
                Button(L.tourNext, action: tour.skipStep)
            }
        }
    }

    private func progress(_ n: Int) -> some View {
        HStack(spacing: 6) {
            ForEach(Tour.asks.indices, id: \.self) { i in
                Capsule().fill(i < n || i == n && tour.isDone ? AnyShapeStyle(Theme.glow) : AnyShapeStyle(.white.opacity(i == n ? 0.55 : 0.2)))
                    .frame(width: i == n ? 30 : 14, height: 5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L.tourProgress(n + 1, of: Tour.asks.count))
    }

    private func footer(@ViewBuilder _ trailing: () -> some View) -> some View {
        HStack(spacing: 10) {
            Button(L.tourSkip, action: skip).buttonStyle(.plain).foregroundStyle(.white.opacity(0.7))
            Spacer()
            trailing()
        }
        .controlSize(.large).padding(.horizontal, 24).padding(.bottom, 20)
    }

    // MARK: Over to you

    private var ending: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L.tourEndTitle).font(.system(size: 44, weight: .black).width(.condensed)).accessibilityAddTraits(.isHeader)
            Text(L.tourEndBody).font(.title3).foregroundStyle(.white.opacity(0.8))
            VStack(alignment: .leading, spacing: 12) {
                if VoiceFollower.isSupported {
                    Toggle(isOn: $model.voice) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label(L.tourVoice, systemImage: "waveform").font(.headline)
                            Text(model.voice && model.voiceFollower.state == .microphoneDenied ? L.voiceDenied : L.tourVoiceNote)
                                .foregroundStyle(.white.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .toggleStyle(.switch)
                    Divider()
                }
                Label(L.tourSharing, systemImage: "rectangle.inset.filled.and.person.filled")
                    .foregroundStyle(.white.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16).background(.black.opacity(0.35), in: .rect(cornerRadius: 16))
            HStack(spacing: 10) {
                Spacer()
                Button(L.tryPractice, action: practice)
                Button(L.writeScript, action: write).buttonStyle(GlowButtonStyle()).keyboardShortcut(.defaultAction)
            }
            .controlSize(.large).padding(.top, 4)
        }
        .padding(.horizontal, 30).padding(.top, 34).padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The one main action, in the prompter's own light. Stays readable while another app is active, unlike the system's prominent style on this dark a window.
private struct GlowButtonStyle: ButtonStyle {
    var isLarge = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(isLarge ? .title3.weight(.semibold) : .body.weight(.semibold)).foregroundStyle(.black)
            .padding(.horizontal, isLarge ? 26 : 16).frame(height: isLarge ? 44 : 30)
            .background(Capsule().fill(Theme.glow)).brightness(configuration.isPressed ? -0.12 : 0)
            .contentShape(Capsule())
    }
}

// MARK: - Pictures

/// Light falling from the top of the window, where the prompter is; brighter once it is out.
private struct Spotlight: View {
    let isLit: Bool
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.16, green: 0.12, blue: 0.40), Color(red: 0.04, green: 0.05, blue: 0.16)], startPoint: .top, endPoint: .bottom)
            EllipticalGradient(colors: [Theme.glow.opacity(isLit ? 0.55 : 0.3), .clear], center: .top, startRadiusFraction: 0, endRadiusFraction: isLit ? 0.75 : 0.55)
            EllipticalGradient(colors: [Color(red: 1.0, green: 0.45, blue: 0.75).opacity(0.28), .clear], center: .bottomTrailing, startRadiusFraction: 0, endRadiusFraction: 0.6)
        }
        .accessibilityHidden(true)
    }
}

/// Runs a small loop, or holds still with Reduce Motion.
private struct Loop<Content: View>: View {
    var seconds = 0.6
    @ViewBuilder let content: (Bool) -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        if reduceMotion { content(false) } else {
            PhaseAnimator([false, true]) { content($0) } animation: { _ in .easeInOut(duration: seconds) }
        }
    }
}

/// Arrows on their way to the camera.
private struct Rising: View {
    var body: some View {
        Loop(seconds: 0.7) { up in
            VStack(spacing: -10) {
                Image(systemName: "chevron.compact.up").opacity(up ? 1 : 0.3)
                Image(systemName: "chevron.compact.up").opacity(up ? 0.4 : 1)
            }
            .font(.system(size: 46, weight: .bold)).foregroundStyle(Theme.glow).offset(y: up ? -8 : 4)
        }
        .accessibilityHidden(true)
    }
}

private struct Clicking: View {
    var body: some View {
        Loop(seconds: 0.55) { down in
            ZStack {
                Circle().stroke(Theme.glow, lineWidth: 3).frame(width: 64, height: 64).scaleEffect(down ? 1.35 : 0.5).opacity(down ? 0 : 0.9)
                Image(systemName: "cursorarrow").font(.system(size: 58, weight: .semibold)).scaleEffect(down ? 0.86 : 1).offset(x: 16, y: 22)
            }
        }
    }
}

/// Two fingertips on a trackpad.
private struct Scrolling: View {
    var body: some View {
        Loop(seconds: 0.8) { up in
            RoundedRectangle(cornerRadius: 16).fill(.white.opacity(0.12)).stroke(.white.opacity(0.3)).frame(width: 140, height: 96)
                .overlay {
                    HStack(spacing: 10) { Capsule().offset(y: -4); Capsule().offset(y: 4) }
                        .foregroundStyle(Theme.glow).frame(width: 46, height: 34).offset(y: up ? -18 : 18)
                }
        }
    }
}

private struct Pressing: View {
    let keys: [String]
    var body: some View {
        Loop(seconds: 0.6) { down in
            HStack(spacing: 10) {
                ForEach(keys, id: \.self) { key in
                    Text(key).font(.system(size: 34, weight: .semibold, design: .rounded)).padding(.horizontal, 16).frame(minWidth: 66, minHeight: 66)
                        .background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(down ? 0.3 : 0.16)))
                        .background(RoundedRectangle(cornerRadius: 14).fill(.black.opacity(0.5)).offset(y: down ? 1 : 6))
                        .offset(y: down ? 5 : 0)
                }
            }
        }
    }
}

/// Cue cards thrown in the air once, for getting through it.
private struct CueCards: View {
    @State private var start = Date.now
    @State private var isOver = false
    private static let colors = [Color(red: 0.35, green: 0.85, blue: 1), Color(red: 0.65, green: 0.55, blue: 1), Color(red: 1, green: 0.45, blue: 0.75), .white]

    var body: some View {
        TimelineView(.animation(paused: isOver)) { time in
            let t = time.date.timeIntervalSince(start)
            if !isOver {
                Canvas { context, size in
                    for i in 0..<34 {
                        let a = Double(i) * 2.399, speed = 170 + Double(i * 53 % 190)       // spread evenly, without a random source to redraw differently
                        let x = size.width / 2 + cos(a) * speed * t * 0.9, y = -10 + abs(sin(a)) * speed * t * 0.5 + 190 * t * t
                        var card = context
                        card.opacity = max(0, min(1, 2.6 - t))
                        card.translateBy(x: x, y: y)
                        card.rotate(by: .radians(a + t * (i.isMultiple(of: 2) ? 5 : -4)))
                        card.fill(Path(CGRect(x: -7, y: -4.5, width: 14, height: 9)), with: .color(Self.colors[i % 4]))
                    }
                }
            }
        }
        .task { try? await Task.sleep(for: .seconds(3)); isOver = true }
    }
}
