// ReminderController.swift
// Purpose: show the reminder bubble when ReminderPolicy says so, and hide it a few seconds later.
import AppKit
import MendoCore

@MainActor
final class ReminderController {
    /// How long the bubble stays, in seconds.
    private static let displayTime: TimeInterval = 5
    private static let pauseLength: TimeInterval = 60 * 60

    private let model: AppModel
    private let isWindowOpen: () -> Bool
    private let anchor: () -> PanelAnchor?
    private let onOpen: () -> Void

    private var lastReset = Date()
    private var pausedUntil: Date?
    private var isScreenLocked = false
    private var lastDecision: ReminderPolicy.Decision?
    private var panel: FloatingPanel?
    private var hideTask: Task<Void, Never>?

    /// - Parameters:
    ///   - model: shared state.
    ///   - isWindowOpen: whether the main window is open.
    ///   - anchor: where to hang the bubble, or nil if there is no screen.
    ///   - onOpen: called when the bubble is clicked.
    init(
        model: AppModel, isWindowOpen: @escaping () -> Bool, anchor: @escaping () -> PanelAnchor?,
        onOpen: @escaping () -> Void
    ) {
        self.model = model
        self.isWindowOpen = isWindowOpen
        self.anchor = anchor
        self.onOpen = onOpen
        observeScreenLock()
    }

    var isPaused: Bool { pausedUntil.map { $0 > Date() } ?? false }

    /// Pauses reminders for an hour, or resumes them.
    func togglePause() {
        pausedUntil = isPaused ? nil : Date().addingTimeInterval(Self.pauseLength)
        if isPaused { hide() }
        Log.reminder.info("Paused: \(self.isPaused)")
    }

    /// Restarts the interval. Called when the main window closes.
    func restartInterval() { lastReset = Date() }

    /// Shows the bubble if it is due. Called every few seconds.
    func check() {
        // Never replace a bubble that is still visible, for example while the pointer is on it.
        guard panel == nil else { return }
        let decision = ReminderPolicy.decide(
            .init(
                now: Date(), lastReset: lastReset, intervalMinutes: Preferences.reminderMinutes,
                pausedUntil: pausedUntil, isWindowOpen: isWindowOpen(),
                isListEmpty: model.currentTask == nil, isScreenLocked: isScreenLocked,
                idleSeconds: Self.idleSeconds()))
        // Log changes only: this runs several times a minute.
        if decision != lastDecision {
            Log.reminder.info("Decision: \(decision.rawValue, privacy: .public)")
            lastDecision = decision
        }
        if decision == .show { show() }
    }

    /// Hides the bubble, if any.
    func hide() {
        hideTask?.cancel()
        panel?.orderOut(nil)
        panel = nil
    }

    /// Shows the current task without taking the keyboard focus.
    private func show() {
        guard let task = model.currentTask, let anchor = anchor() else { return }
        let panel = FloatingPanel(acceptsKeyboard: false)
        let view = BubbleView(
            model: model, task: task,
            onOpen: { [weak self] in
                self?.hide()
                self?.onOpen()
            },
            onHover: { [weak self] isHovering in
                if isHovering { self?.hideTask?.cancel() } else { self?.scheduleHide() }
            })
        let host = FirstClickHostingView(rootView: view)
        panel.contentView = host
        panel.place(size: host.fittingSize, below: anchor)
        panel.orderFrontRegardless()
        self.panel = panel
        lastReset = Date()
        scheduleHide()
        Log.reminder.info("Shown for \(task.id, privacy: .public)")
    }

    /// Hides the bubble after the display time, replacing any earlier schedule.
    private func scheduleHide() {
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.displayTime))
            guard !Task.isCancelled else { return }
            self?.hide()
        }
    }

    /// Tracks whether the screen is locked. macOS only announces it through these notifications.
    private func observeScreenLock() {
        for (name, isLocked) in [
            ("com.apple.screenIsLocked", true), ("com.apple.screenIsUnlocked", false),
        ] {
            DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name(name), object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.isScreenLocked = isLocked }
            }
        }
    }

    /// Seconds since the last keyboard or mouse input. Needs no permission.
    private static func idleSeconds() -> TimeInterval {
        // All bits set is Core Graphics' "any input event", which has no Swift name.
        guard let anyInput = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }
}
