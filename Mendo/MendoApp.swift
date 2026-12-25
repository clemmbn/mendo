// MendoApp.swift
// Purpose: app entry point. Creates the menu bar item, the windows and the periodic check.
// Constraint: no Dock icon (LSUIElement in the build settings).
import AppKit
import KeyboardShortcuts
import MendoCore
import SwiftUI

@main
struct MendoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // Also gives the app a standard main menu, without which copy, paste and undo
        // would not work in text fields.
        Settings { SettingsView(model: appDelegate.model, updates: appDelegate.updates) }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// How often the day change and the reminder are checked, in seconds.
    private static let checkInterval: TimeInterval = 15

    let model = AppModel(
        store: TaskStore(fileURL: TaskStore.standardFileURL), backups: BackupController())
    let updates = UpdateController()
    private var settingsWindow: NSWindow?
    /// Kept alive to keep listening for the signal.
    private var quitSignal: DispatchSourceSignal?

    // Explicit types: these refer to each other, which the compiler cannot infer.
    private lazy var mainPanel: MainPanelController = MainPanelController(
        model: model,
        isOverIcon: { [weak self] in self?.statusItem.contains($0) ?? false },
        onClose: { [weak self] in self?.reminders.restartInterval() })
    private lazy var reminders: ReminderController = ReminderController(
        model: model,
        isWindowOpen: { [weak self] in self?.mainPanel.isOpen ?? false },
        onOpen: { [weak self] in self?.open(on: ReminderController.screen) })
    private lazy var statusItem: StatusItemController = StatusItemController(
        actions: .init(
            toggle: { [weak self] in self?.toggle(on: Self.screenUnderPointer) },
            openSettings: { [weak self] in self?.openSettings() },
            togglePause: { [weak self] in self?.reminders.togglePause() },
            isPaused: { [weak self] in self?.reminders.isPaused ?? false },
            timer: { [weak self] in self?.model.timer },
            toggleTimerPause: { [weak self] in self?.model.toggleTimerPause() },
            stopTimer: { [weak self] in self?.model.stopTimer() }))
    private lazy var timerController: TimerController = TimerController(
        model: model,
        onTick: { [weak self] in self?.updateStatusItem() },
        onShow: { [weak self] in self?.reminders.hide() },
        onOpen: { [weak self] in
            self?.open(on: ReminderController.screen)
            self?.model.show(.timer)
        })

    /// Starts everything once the app has launched.
    func applicationDidFinishLaunching(_ notification: Notification) {
        Log.app.info("Launched")
        quitNormallyWhenKilled()
        Preferences.registerDefaults()
        LaunchAtLogin.apply(Preferences.launchAtLogin)
        followModel()
        KeyboardShortcuts.onKeyDown(for: .toggleMendo) { [weak self] in
            Log.app.info("Shortcut pressed")
            self?.toggle(on: NSScreen.main)
        }
        // The key code is a physical position, which is what matters when a shortcut stays silent.
        let shortcut = KeyboardShortcuts.getShortcut(for: .toggleMendo)
        Log.app.info("Shortcut key code \(shortcut?.carbonKeyCode ?? -1)")
        startChecks()
        updates.start()
    }

    /// Turns the signal sent by `kill` and `pkill` into a normal quit. By default it ends the app at
    /// once, without `applicationWillTerminate`, which would lose the edit or tick in progress.
    private func quitNormallyWhenKilled() {
        // The default action must be off for the source below to be the one that decides.
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler {
            MainActor.assumeIsolated {
                Log.app.info("Asked to quit by a signal")
                NSApp.terminate(nil)
            }
        }
        source.resume()
        quitSignal = source
    }

    /// Saves anything in progress before quitting.
    func applicationWillTerminate(_ notification: Notification) {
        model.settle()
        model.backups.finish()
        Log.app.info("Quitting")
    }

    /// Opening the app again, for example from Raycast, opens the window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        open(on: NSScreen.main)
        return false
    }

    /// Checks the day and the reminder regularly, and right after the Mac wakes.
    private func startChecks() {
        // One short timer rather than exact ones: timers stop during sleep, and this also covers
        // clock and time zone changes. Each check only compares a few dates.
        let timer = Timer.scheduledTimer(withTimeInterval: Self.checkInterval, repeats: true) {
            [weak self] _ in MainActor.assumeIsolated { self?.check() }
        }
        timer.tolerance = 5
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                Log.app.info("Mac woke up")
                self?.check()
            }
        }
    }

    /// Starts a new day if needed, shows the reminder if it is due, and installs a waiting update.
    private func check() {
        model.startNewDayIfNeeded()
        // The timer has its own ticks. This catches up right after the Mac wakes.
        timerController.tick()
        reminders.check()
        updates.installIfIdle(updateContext)
    }

    /// What Mendo is doing now, to decide whether a restart would lose or interrupt anything.
    private var updateContext: UpdatePolicy.Context {
        .init(
            isAutomatic: updates.isAutomatic, isWindowOpen: mainPanel.isOpen,
            isSettingsOpen: settingsWindow?.isVisible ?? false, hasTimer: model.timer != nil,
            areRemindersPaused: reminders.isPaused, isReminderVisible: reminders.isVisible,
            hasPendingTicks: model.pendingTicks.count > 0)
    }

    /// Keeps the menu bar and the end-of-timer bubble up to date with the model.
    private func followModel() {
        // Observation reports a single change, so register again each time.
        withObservationTracking {
            _ = (model.openCount, model.timer, model.isWindowOpen)
        } onChange: { [weak self] in
            Task { @MainActor in self?.followModel() }
        }
        updateStatusItem()
        timerController.sync()
    }

    /// Shows the current count or countdown in the menu bar.
    private func updateStatusItem() { statusItem.update(count: model.openCount, timer: model.timer) }

    /// Opens or closes the main window.
    /// - Parameter screen: where to open it.
    private func toggle(on screen: NSScreen?) {
        if mainPanel.isOpen { mainPanel.close() } else { open(on: screen) }
    }

    /// Opens the main window with an up-to-date list.
    /// - Parameter screen: where to open it.
    private func open(on screen: NSScreen?) {
        guard !mainPanel.isOpen, let anchor = anchor(on: screen) else { return }
        model.startNewDayIfNeeded()
        reminders.hide()
        mainPanel.open(at: anchor)
    }

    /// Where panels hang on a screen, or nil if no screen is connected.
    /// - Parameter screen: the wanted screen. The first one is used if it is nil.
    private func anchor(on screen: NSScreen?) -> PanelAnchor? {
        (screen ?? NSScreen.screens.first).map { statusItem.anchor(on: $0) }
    }

    /// The screen whose menu bar was just clicked.
    private static var screenUnderPointer: NSScreen? {
        NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }
    }

    /// Shows the settings in a plain window. SwiftUI's own settings window opens behind other apps
    /// when the app has no Dock icon.
    private func openSettings() {
        if settingsWindow == nil {
            let settings = SettingsView(model: model, updates: updates)
            let window = NSWindow(contentViewController: NSHostingController(rootView: settings))
            window.title = "Mendo Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}
