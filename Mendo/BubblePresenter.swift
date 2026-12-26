// BubblePresenter.swift
// Purpose: slide a bubble into the top right corner of a screen, and fade it out. Shared by the
// reminder and the end of the timer, so both look and move the same.
import AppKit
import SwiftUI

@MainActor
final class BubblePresenter {
    private var panel: FloatingPanel?
    /// Where the bubble rests once it has slid in. The panel's own frame is not reliable while it
    /// is still moving.
    private var restingFrame = CGRect.zero

    var isVisible: Bool { panel != nil }

    /// Shows a bubble without taking the keyboard focus, in place of any earlier one.
    /// - Parameters:
    ///   - view: the content, which sets the size.
    ///   - screen: where to show it.
    func show(_ view: some View, on screen: NSScreen) {
        hide()
        let panel = FloatingPanel(acceptsKeyboard: false)
        let host = FirstClickHostingView(rootView: view)
        let size = host.fittingSize
        panel.fill(with: host)
        slideIn(panel, size: size, on: screen)
        self.panel = panel
    }

    /// Fades the bubble out, if any.
    func hide() {
        guard let panel else { return }
        // Forgotten at once, so that nothing waits for the end of the animation.
        self.panel = nil
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            panel.animator().alphaValue = 0
        } completionHandler: {
            panel.orderOut(nil)
        }
    }

    /// Follows the content's height, keeping the top edge in place. Called on every frame while the
    /// height is animating.
    /// - Parameter height: the height the bubble must have now.
    func resize(to height: CGFloat) {
        // Whole points, as macOS does with windows. Otherwise a tiny difference between the first
        // measure and the height the bubble was shown with would interrupt the slide.
        let height = height.rounded()
        guard let panel, height > 0, height != restingFrame.height.rounded() else { return }
        restingFrame.origin.y = restingFrame.maxY - height
        restingFrame.size.height = height
        // Through the animator, to replace the slide if it is still running. It would otherwise end by
        // putting the first height back.
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            panel.animator().setFrame(restingFrame, display: true)
        }
        panel.invalidateShadow()
    }

    /// Brings the bubble into the top right corner, where macOS shows its own notifications. The
    /// movement is what catches the eye.
    /// - Parameters:
    ///   - panel: the bubble's panel.
    ///   - size: the bubble's size.
    ///   - screen: where to show it.
    private func slideIn(_ panel: FloatingPanel, size: CGSize, on screen: NSScreen) {
        let margin: CGFloat = 16
        let bounds = screen.visibleFrame
        let end = CGRect(
            x: bounds.maxX - size.width - margin, y: bounds.maxY - size.height - margin,
            width: size.width, height: size.height)
        restingFrame = end
        // Starts within the margin: any further, it would show on a screen placed to the right.
        let distance = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : margin
        // Replaces the panel's default effect, which would play at the same time.
        panel.animationBehavior = .none
        panel.alphaValue = 0
        panel.setFrame(end.offsetBy(dx: distance, dy: 0), display: true)
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.35
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
            panel.animator().setFrame(end, display: true)
        }
    }
}
