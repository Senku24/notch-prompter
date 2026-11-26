import AppKit
import Combine
import SwiftUI

/// Owns the notch panel: placement, expand/collapse animation, tick timer, re-anchoring.
@MainActor
final class PrompterController {
    private let model: AppModel
    private let vm: PrompterViewModel
    private var panel: PrompterPanel?
    private var timer: Timer?
    private var bag = Set<AnyCancellable>()
    private var animationGeneration = 0

    var isVisible: Bool { model.prompterVisible }

    init(model: AppModel) {
        self.model = model
        vm = PrompterViewModel(geometry: Self.currentGeometry())
        vm.onClose = { [weak self] in self?.hide() }

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.reanchor() }.store(in: &bag)
        NSWorkspace.shared.notificationCenter
            .publisher(for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
            .sink { [weak self] _ in
                self?.vm.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            }.store(in: &bag)
        model.$script.dropFirst().sink { [weak self] _ in self?.relayoutSoon() }.store(in: &bag)
        model.$fontSize.dropFirst().sink { [weak self] _ in self?.relayoutSoon() }.store(in: &bag)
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

    private var expandedFrame: CGRect {
        vm.geometry.expandedFrame(panelWidth: PrompterMetrics.width,
                                  bodyHeight: PrompterMetrics.bodyHeight(lineHeight: vm.wrapped.lineHeight))
    }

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
        panel?.setFrame(expandedFrame, display: true)
    }

    private func reanchor() {
        vm.geometry = Self.currentGeometry()
        guard isVisible else { return }
        panel?.setFrame(expandedFrame, display: true)
    }

    // MARK: Show / hide

    func toggle() { isVisible ? hide() : show() }

    func show() {
        guard model.canStart, !isVisible else { return }
        model.saveNow()
        vm.geometry = Self.currentGeometry()
        vm.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        relayoutNow()

        let panel = self.panel ?? makePanel()
        self.panel = panel
        model.prompterVisible = true
        animationGeneration += 1
        let gen = animationGeneration
        let target = expandedFrame

        if vm.reduceMotion {
            panel.setFrame(target, display: true)
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.15
                panel.animator().alphaValue = 1
            }, completionHandler: { [weak self] in MainActor.assumeIsolated { self?.beginReading(gen) } })
        } else {
            panel.alphaValue = 1
            panel.setFrame(vm.geometry.collapsedFrame, display: true)
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.38
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
                panel.animator().setFrame(target, display: true)
            }, completionHandler: { [weak self] in MainActor.assumeIsolated { self?.beginReading(gen) } })
        }
    }

    private func beginReading(_ gen: Int) {
        guard gen == animationGeneration, isVisible else { return }
        model.engine.start()
        timer?.invalidate()
        let t = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.engine.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func hide() {
        guard isVisible, let panel else { return }
        timer?.invalidate(); timer = nil
        model.engine.stop()
        model.prompterVisible = false
        animationGeneration += 1
        let gen = animationGeneration
        let done: @Sendable () -> Void = { [weak self] in
            MainActor.assumeIsolated {
                guard let self, gen == self.animationGeneration else { return }
                panel.orderOut(nil)
            }
        }
        if vm.reduceMotion {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.12
                panel.animator().alphaValue = 0
            }, completionHandler: done)
        } else {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.26
                ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
                panel.animator().setFrame(vm.geometry.collapsedFrame, display: true)
            }, completionHandler: done)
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
