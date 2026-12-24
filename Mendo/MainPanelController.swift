// MainPanelController.swift
// Purpose: open, close and size the main window.
import AppKit
import MendoCore

@MainActor
final class MainPanelController: NSObject, NSWindowDelegate {
    private let model: AppModel
    private let onClose: () -> Void
    private var anchor: PanelAnchor?
    private lazy var panel = makePanel()
    /// Last height reported by the content. The first value only lasts until it is measured.
    private var contentHeight: CGFloat = 120

    /// - Parameters:
    ///   - model: shared state.
    ///   - onClose: called after the window closes.
    init(model: AppModel, onClose: @escaping () -> Void) {
        self.model = model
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
        Log.app.info("Window opened, \(self.model.openCount) open tasks")
    }

    /// Closes the window after saving anything in progress.
    func close() {
        guard isOpen else { return }
        model.isWindowOpen = false
        model.settle()
        panel.orderOut(nil)
        // Now rather than on opening, so the window already has the list's height by then.
        model.isShowingHistory = false
        Log.app.info("Window closed")
        onClose()
    }

    /// Clicking another app leaves the window open but saves the edit in progress.
    func windowDidResignKey(_ notification: Notification) { model.commitEdit() }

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
        panel.contentView = host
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
