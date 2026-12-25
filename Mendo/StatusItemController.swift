// StatusItemController.swift
// Purpose: the menu bar icon with its task count and right-click menu, and where panels hang from it.
import AppKit
import MendoCore

@MainActor
final class StatusItemController: NSObject {
    /// What the icon and its menu can trigger.
    struct Actions {
        let toggle: () -> Void
        let openSettings: () -> Void
        let togglePause: () -> Void
        let isPaused: () -> Bool
    }

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let actions: Actions
    /// The count inside the icon now, or nil if there is none.
    private var shownCount: Int?

    /// - Parameter actions: callbacks for clicks and menu items.
    init(actions: Actions) {
        self.actions = actions
        super.init()
        guard let button = item.button else { return }
        showIcon(count: nil)
        button.imagePosition = .imageLeading
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    /// Shows the number of open tasks inside the icon, or the empty icon at zero.
    /// - Parameter count: open tasks.
    func update(count: Int) {
        let countInside = CountIcon.range.contains(count) ? count : nil
        if countInside != shownCount { showIcon(count: countInside) }
        // A count too long for the icon goes next to it.
        item.button?.title = count > CountIcon.range.upperBound ? " \(count)" : ""
    }

    /// Changes the icon to match the number of open tasks.
    /// - Parameter count: the number to draw inside the icon, or nil for none.
    private func showIcon(count: Int?) {
        // Marked as a template in the asset catalog, so macOS colors it to suit the menu bar.
        let icon = NSImage(named: "MenuBarIcon")
        // With no image and no open task, the item would be invisible and Mendo out of reach.
        if icon == nil { Log.app.error("Menu bar icon missing, using a system symbol") }
        let logo = icon ?? NSImage(systemSymbolName: "square", accessibilityDescription: nil)
        let image = count.flatMap { count in logo.map { CountIcon.image(count: count, logo: $0) } } ?? logo
        // VoiceOver cannot read a number that is part of an image.
        image?.accessibilityDescription = count.map { "Mendo, open tasks: \($0)" } ?? "Mendo"
        item.button?.image = image
        shownCount = count
        Log.app.debug("Icon count inside: \(count ?? 0)")
    }

    /// Whether a point is on the icon.
    /// - Parameter point: position on screen, from the bottom left.
    func contains(_ point: CGPoint) -> Bool {
        guard let frame = item.button?.window?.frame else { return false }
        // Unlike `contains`, includes the top edge, where the pointer stops against the screen.
        return NSMouseInRect(point, frame, false)
    }

    /// Finds where a panel should hang on the given screen.
    /// - Parameter screen: the screen the user is working on.
    /// - Returns: below the icon, or the top right if the icon is hidden or on another screen.
    func anchor(on screen: NSScreen) -> PanelAnchor {
        let gap: CGFloat = 6
        if let frame = item.button?.window?.frame, isVisible(frame, on: screen) {
            return PanelAnchor(point: CGPoint(x: frame.midX, y: frame.minY - gap), screen: screen)
        }
        Log.app.info("Icon not visible on the active screen, using the top right")
        // `place` moves the panel back inside the screen, so the corner itself is enough.
        let bounds = screen.visibleFrame
        return PanelAnchor(point: CGPoint(x: bounds.maxX, y: bounds.maxY - gap), screen: screen)
    }

    /// Whether the icon can be seen on a screen.
    /// - Parameters:
    ///   - frame: the icon's frame.
    ///   - screen: the screen to check.
    private func isVisible(_ frame: CGRect, on screen: NSScreen) -> Bool {
        guard screen.frame.contains(CGPoint(x: frame.midX, y: frame.midY)) else { return false }
        // On a screen with a notch, only the areas on either side of it are visible.
        guard let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea
        else { return true }
        return frame.midX <= left.maxX || frame.midX >= right.minX
    }

    /// Left click toggles the window, right click opens the menu.
    @objc private func clicked() {
        guard NSApp.currentEvent?.type == .rightMouseUp else {
            actions.toggle()
            return
        }
        // A permanent menu would also open on left click, so attach it only for this click.
        item.menu = makeMenu()
        item.button?.performClick(nil)
        item.menu = nil
    }

    /// Builds the menu each time, so the pause item matches the current state.
    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        let pauseTitle = actions.isPaused() ? "Resume Reminders" : "Pause Reminders for 1 Hour"
        menu.addItem(withTitle: pauseTitle, action: #selector(pauseClicked), keyEquivalent: "")
            .target = self
        menu.addItem(withTitle: "Settings…", action: #selector(settingsClicked), keyEquivalent: ",")
            .target = self
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Quit Mendo", action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q")
        return menu
    }

    @objc private func pauseClicked() { actions.togglePause() }
    @objc private func settingsClicked() { actions.openSettings() }
}
