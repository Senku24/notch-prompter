import AppKit
import Combine
import SwiftUI

/// Owns the notch overlay: placement, pop-out / minimize animation, hover growth, tick timer, re-anchoring.
@MainActor
final class PrompterController {
    private enum Presentation { case hidden, showing, shown, hiding }

    private let model: AppModel
    private let vm: PrompterViewModel
    private var panel: PrompterPanel?
    private var timer: Timer?
    private var bag = Set<AnyCancellable>()
    private var presentation: Presentation = .hidden
    private var generation = 0

    /// Called when the user asks to go back to writing.
    var onEdit: () -> Void = {}

    var isVisible: Bool { model.prompterVisible }

    init(model: AppModel) {
        self.model = model
        vm = PrompterViewModel(geometry: Self.currentGeometry())
        vm.onMinimize = { [weak self] in self?.hide() }
        vm.onEdit = { [weak self] in self?.hide(); self?.onEdit() }

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.reanchor() }.store(in: &bag)
        NSWorkspace.shared.notificationCenter
            .publisher(for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
            .sink { [weak self] _ in
                self?.vm.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            }.store(in: &bag)
        model.$script.dropFirst().sink { [weak self] _ in self?.relayoutSoon() }.store(in: &bag)
        model.$fontSize.dropFirst().sink { [weak self] _ in self?.relayoutSoon() }.store(in: &bag)
        model.engine.$isHovering.removeDuplicates().dropFirst()
            .sink { [weak self] _ in self?.applyHoverFrame() }.store(in: &bag)
    }

    // MARK: Screen

    /// The notched display if there is one, otherwise the primary (menu-bar) display.
    static func targetScreen() -> NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.screens.first
    }

    static func currentGeometry() -> NotchGeometry {
        guard let s = targetScreen() else {
            return NotchGeometry(screenFrame: CGRect(x: 0, y: 0, width: 1440, height: 900),
                                 visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 875),
                                 safeAreaTop: 0, auxiliaryTopLeft: nil, auxiliaryTopRight: nil)
        }
        return NotchGeometry(screenFrame: s.frame, visibleFrame: s.visibleFrame,
                             safeAreaTop: s.safeAreaInsets.top,
                             auxiliaryTopLeft: s.auxiliaryTopLeftArea,
                             auxiliaryTopRight: s.auxiliaryTopRightArea)
    }

    private func restingFrame(hovering: Bool) -> CGRect {
        vm.geometry.frame(
            width: PrompterMetrics.width + (hovering ? PrompterMetrics.hoverGrowX : 0),
            bodyHeight: PrompterMetrics.bodyHeight(lineHeight: vm.wrapped.lineHeight)
                + (hovering ? PrompterMetrics.hoverGrowY : 0))
    }

    private var currentFrame: CGRect { restingFrame(hovering: model.engine.isHovering) }

    // MARK: Layout

    private func relayoutNow() {
        let wrapped = TextLayout.wrap(model.script, fontSize: model.fontSize, width: PrompterMetrics.textWidth)
        vm.fontSize = model.fontSize
        vm.wrapped = wrapped
        model.engine.setLines(weights: wrapped.lines.map(\.weight))
    }

    private func relayoutSoon() {
        guard isVisible else { return }
        relayoutNow()
        panel?.setFrame(currentFrame, display: false)
    }

    private func reanchor() {
        vm.geometry = Self.currentGeometry()
        guard isVisible else { return }
        panel?.setFrame(currentFrame, display: false)
    }

    // MARK: Show / hide

    func toggle() { isVisible ? hide() : show() }

    /// Pop out of the notch: the shell grows from the housing outwards, then the content fades in.
    func show() {
        guard model.canStart, !isVisible else { return }
        model.saveNow()
        vm.geometry = Self.currentGeometry()
        vm.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        relayoutNow()

        let panel = self.panel ?? makePanel()
        self.panel = panel
        model.prompterVisible = true
        presentation = .showing
        generation += 1
        let gen = generation
        let target = restingFrame(hovering: false)
        vm.contentOpacity = 0

        if vm.reduceMotion {
            panel.setFrame(target, display: false)
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.15
                panel.animator().alphaValue = 1
            }, completionHandler: { [weak self] in MainActor.assumeIsolated { self?.finishShowing(gen) } })
            vm.contentOpacity = 1
        } else {
            panel.alphaValue = 1
            panel.setFrame(vm.geometry.collapsedFrame, display: false)
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.5
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 1.25, 0.35, 1)  // gentle overshoot "pop"
                panel.animator().setFrame(target, display: false)
            }, completionHandler: { [weak self] in MainActor.assumeIsolated { self?.finishShowing(gen) } })
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
                guard let self, gen == self.generation else { return }
                withAnimation(.easeOut(duration: 0.28)) { self.vm.contentOpacity = 1 }
            }
        }
    }

    private func finishShowing(_ gen: Int) {
        guard gen == generation, isVisible else { return }
        presentation = .shown
        model.engine.start()
        timer?.invalidate()
        let t = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        if let panel { model.engine.setHovering(panel.frame.contains(NSEvent.mouseLocation)) }
    }

    private func tick() {
        model.engine.tick()
        if model.engine.autoCloseDue { hide() }
    }

    /// Tuck back into the notch (content fades first, shell shrinks into the housing), then leave the screen.
    func hide() {
        guard isVisible, let panel, presentation != .hiding else { return }
        timer?.invalidate(); timer = nil
        model.engine.stop()
        model.prompterVisible = false
        presentation = .hiding
        generation += 1
        let gen = generation
        let done: @Sendable () -> Void = { [weak self] in
            MainActor.assumeIsolated {
                guard let self, gen == self.generation else { return }
                panel.orderOut(nil)
                self.presentation = .hidden
            }
        }
        if vm.reduceMotion {
            withAnimation(.easeIn(duration: 0.12)) { vm.contentOpacity = 0 }
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.15
                panel.animator().alphaValue = 0
            }, completionHandler: done)
        } else {
            withAnimation(.easeIn(duration: 0.16)) { vm.contentOpacity = 0 }
            let collapsed = vm.geometry.collapsedFrame
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.42
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.55, 0.0, 0.25, 1)
                panel.animator().setFrame(collapsed, display: false)
            }, completionHandler: done)
        }
    }

    /// Hovering grows the shell a little (text stays where it is); leaving shrinks it back.
    private func applyHoverFrame() {
        guard presentation == .shown, let panel else { return }
        let target = currentFrame
        if vm.reduceMotion { panel.setFrame(target, display: false); return }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.24
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.25, 1.0, 0.4, 1)
            panel.animator().setFrame(target, display: false)
        }
    }

    private func makePanel() -> PrompterPanel {
        let panel = PrompterPanel()
        let host = PrompterHostingView(rootView: PrompterView(vm: vm, engine: model.engine))
        host.sizingOptions = []
        host.onHover = { [weak self] in self?.model.engine.setHovering($0) }
        host.wantsLayer = true
        host.layer?.backgroundColor = .clear
        panel.contentView = host
        return panel
    }
}
