// FloatingPanel.swift
// Purpose: the borderless floating panel used by the main window and the reminder bubble.
import AppKit
import SwiftUI

/// Panel that floats above other apps without activating Mendo.
final class FloatingPanel: NSPanel {
    private let acceptsKeyboard: Bool
    private let onEscape: () -> Void

    /// - Parameters:
    ///   - acceptsKeyboard: false for the bubble, which must never take the keyboard focus.
    ///   - onEscape: called when Esc is pressed.
    init(acceptsKeyboard: Bool, onEscape: @escaping () -> Void = {}) {
        self.acceptsKeyboard = acceptsKeyboard
        self.onEscape = onEscape
        // nonactivatingPanel: the previous app stays active and gets the keyboard back on close.
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
            defer: true)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        animationBehavior = .utilityWindow
    }

    override var canBecomeKey: Bool { acceptsKeyboard }

    /// Puts the text cursor after the last character when a text field takes the keyboard focus.
    /// macOS selects the field's whole text at that point, so the next key would erase it. Done here
    /// rather than in the views, which hear of the focus later: the selection would show for an
    /// instant.
    /// - Parameter responder: the view that should take the focus.
    /// - Returns: false if the focus could not move.
    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        guard super.makeFirstResponder(responder) else { return false }
        // While a field is being edited, the first responder is a text view shared by all fields.
        if responder is NSTextField, let editor = firstResponder as? NSTextView {
            editor.setSelectedRange(NSRange(location: editor.string.utf16.count, length: 0))
        }
        return true
    }

    /// Catches Esc before text fields do, because they would only clear or end their own editing.
    override func sendEvent(_ event: NSEvent) {
        let escapeKeyCode: UInt16 = 53
        // While an accent or input method is composing, Esc must cancel that instead.
        let isComposing = (firstResponder as? NSTextView)?.hasMarkedText() ?? false
        if event.type == .keyDown, event.keyCode == escapeKeyCode, !isComposing {
            onEscape()
            return
        }
        super.sendEvent(event)
    }

    /// Shows a view that fills the panel. Only `setFrame` then sizes the panel.
    /// - Parameter host: the SwiftUI content.
    func fill(with host: NSView) {
        // Inside a plain view rather than as the panel's own content view. There, SwiftUI also
        // resizes the panel by itself, and with Mendo doing the same, each change could ask for
        // another layout until macOS stopped the app.
        let container = NSView()
        host.autoresizingMask = [.width, .height]
        container.addSubview(host)
        contentView = container
    }

    /// Resizes the panel and hangs it below an anchor, inside the screen.
    /// - Parameters:
    ///   - size: the new size.
    ///   - anchor: where to hang it.
    func place(size: CGSize, below anchor: PanelAnchor) {
        let margin: CGFloat = 8
        let bounds = anchor.screen.visibleFrame
        let x = min(
            max(anchor.point.x - size.width / 2, bounds.minX + margin),
            bounds.maxX - size.width - margin)
        setFrame(
            CGRect(x: x, y: anchor.point.y - size.height, width: size.width, height: size.height),
            display: true)
        invalidateShadow()
    }
}

/// Top center of a panel, and the screen it belongs to.
struct PanelAnchor {
    let point: CGPoint
    let screen: NSScreen
}

/// Hosting view that reacts to the first click even when its window is not focused.
final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
