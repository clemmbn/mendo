// MainPanelController.swift
// Purpose: open, close and size the main window, and close it on a click outside Mendo.
import AppKit
import MendoCore

@MainActor
final class MainPanelController: NSObject, NSWindowDelegate {
    private let model: AppModel
    private let isOverIcon: (CGPoint) -> Bool
    private let onClose: () -> Void
    /// Watches clicks in other apps, only while the window is open.
    private var clickMonitor: Any?
    private var anchor: PanelAnchor?
    private lazy var panel = makePanel()
    /// Last height reported by the content. The first value only lasts until it is measured.
    private var contentHeight: CGFloat = 120

    /// - Parameters:
    ///   - model: shared state.
    ///   - isOverIcon: whether a point on screen is on the menu bar icon.
    ///   - onClose: called after the window closes.
    init(
        model: AppModel, isOverIcon: @escaping (CGPoint) -> Bool, onClose: @escaping () -> Void
    ) {
        self.model = model
        self.isOverIcon = isOverIcon
        self.onClose = onClose
    }

    var isOpen: Bool { model.isWindowOpen }

    /// Opens the window on today's list, ready to type.
    /// - Parameter anchor: where to hang it.
    func open(at anchor: PanelAnchor) {
        self.anchor = anchor
        model.isWindowOpen = true
        // The window may take 60% of the screen. The rest of its content needs about 90 points.
        model.maxListHeight = anchor.screen.visibleFrame.height * 0.6 - 90
        panel.place(size: CGSize(width: MainView.width, height: contentHeight), below: anchor)
        panel.makeKeyAndOrderFront(nil)
        model.requestInputFocus()
        startWatchingClicks()
        Log.app.info("Window opened, \(self.model.openCount) open tasks")
    }

    /// Closes the window after saving anything in progress.
    func close() {
        guard isOpen else { return }
        stopWatchingClicks()
        model.isWindowOpen = false
        model.settle()
        panel.orderOut(nil)
        // Now rather than on opening, so the window already has the list's height by then.
        model.isShowingHistory = false
        Log.app.info("Window closed")
        onClose()
    }

    /// Saves the edit in progress when the keyboard goes elsewhere without a click, for example
    /// with Command-Tab, which leaves the window open.
    func windowDidResignKey(_ notification: Notification) { model.commitEdit() }

    /// Closes the window on the next click in another app, the desktop or the menu bar.
    private func startWatchingClicks() {
        guard clickMonitor == nil else { return }
        // A global monitor rather than losing the keyboard focus: it ignores Command-Tab and
        // windows that take the focus by themselves. It only sees clicks meant for other apps,
        // needs no permission for the mouse, and lets the click through to where it was aimed.
        clickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.clickedOutside() }
        }
        if clickMonitor == nil { Log.app.error("Cannot watch clicks outside the window") }
    }

    private func stopWatchingClicks() {
        clickMonitor.map(NSEvent.removeMonitor)
        clickMonitor = nil
    }

    /// Closes the window, unless the click is on the icon.
    private func clickedOutside() {
        // The icon toggles the window when the button is released. If macOS also reports that
        // click here, closing now would make the icon open the window again.
        guard !isOverIcon(NSEvent.mouseLocation) else {
            Log.app.info("Click on the icon, left to the icon")
            return
        }
        Log.app.info("Click outside the window, closing")
        close()
    }

    /// Creates the panel. Esc first cancels an edit, then closes the window.
    private func makePanel() -> FloatingPanel {
        let panel = FloatingPanel(acceptsKeyboard: true) { [weak self] in
            guard let self else { return }
            if model.editingID != nil { model.cancelEdit() } else { close() }
        }
        panel.delegate = self
        let view = MainView(model: model) { [weak self] height in self?.resize(to: height) }
        let host = FirstClickHostingView(rootView: view)
        // The panel is sized by `resize`, which keeps its top edge in place.
        host.sizingOptions = []
        // Inside a plain view rather than as the window's own content view. There, SwiftUI also
        // resizes the window by itself, and with `resize` doing the same, each change could ask for
        // another layout until macOS stopped the app.
        let container = NSView()
        host.autoresizingMask = [.width, .height]
        container.addSubview(host)
        panel.contentView = container
        return panel
    }

    /// Follows the content's height. Called on every frame while it is animating.
    /// - Parameter height: the height the window must have now.
    private func resize(to height: CGFloat) {
        guard height > 0 else { return }
        // Remember it even when closed: an unchanged height is not reported again on opening.
        contentHeight = height
        guard isOpen, let anchor else { return }
        panel.place(size: CGSize(width: MainView.width, height: height), below: anchor)
    }
}
