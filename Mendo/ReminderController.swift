// ReminderController.swift
// Purpose: show the reminder bubble in the top right corner of the main screen when ReminderPolicy
// says so, and hide it a few seconds later.
import AppKit
import MendoCore

@MainActor
final class ReminderController {
    /// How long the bubble stays, in seconds.
    private static let displayTime: TimeInterval = 7
    /// How long the bubble stays once its task is ticked, in seconds. Long enough to undo the tick.
    private static let tickedDisplayTime: TimeInterval = 3
    private static let pauseLength: TimeInterval = 60 * 60

    private let model: AppModel
    private let isWindowOpen: () -> Bool
    private let onOpen: () -> Void

    private var lastReset = Date()
    private var pausedUntil: Date?
    private var isScreenLocked = false
    private var lastDecision: ReminderPolicy.Decision?
    private let bubble = BubblePresenter()
    private var hideTask: Task<Void, Never>?
    /// Whether the pointer is on the bubble, and whether its task is ticked. Both decide when it hides.
    private var isHovered = false
    private var isTicked = false

    /// - Parameters:
    ///   - model: shared state.
    ///   - isWindowOpen: whether the main window is open.
    ///   - onOpen: called when the bubble is clicked.
    init(
        model: AppModel, isWindowOpen: @escaping () -> Bool, onOpen: @escaping () -> Void
    ) {
        self.model = model
        self.isWindowOpen = isWindowOpen
        self.onOpen = onOpen
        observeScreenLock()
    }

    /// The main display chosen in System Settings, or nil if no screen is connected. macOS lists it
    /// first. `NSScreen.main` is something else: the screen that has the keyboard focus, so the
    /// bubble would move from one screen to another.
    static var screen: NSScreen? { NSScreen.screens.first }

    /// Whether the bubble is on screen.
    var isVisible: Bool { bubble.isVisible }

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
        guard !bubble.isVisible else { return }
        let decision = ReminderPolicy.decide(
            .init(
                now: Date(), lastReset: lastReset, intervalMinutes: Preferences.reminderMinutes,
                pausedUntil: pausedUntil, isWindowOpen: isWindowOpen(),
                isListEmpty: model.currentTask == nil, isScreenLocked: isScreenLocked,
                idleSeconds: Self.idleSeconds(),
                isSilencedByTimer: model.timer?.silencesReminders ?? false))
        // Counts the interval from the end of the break, so that no overdue reminder follows it.
        if decision == .timer { restartInterval() }
        // Log changes only: this runs several times a minute.
        if decision != lastDecision {
            Log.reminder.info("Decision: \(decision.rawValue, privacy: .public)")
            lastDecision = decision
        }
        if decision == .show { show() }
    }

    /// Fades the bubble out, if any.
    func hide() {
        hideTask?.cancel()
        guard bubble.isVisible else { return }
        bubble.hide()
        Log.reminder.info("Hidden")
    }

    /// Shows the current task without taking the keyboard focus.
    private func show() {
        guard let task = model.currentTask else { return }
        guard let screen = Self.screen else {
            Log.reminder.error("Not shown: no screen")
            return
        }
        let hidesText = Preferences.hidesReminderText
        let view = BubbleView(
            model: model, task: task, hidesText: hidesText,
            onOpen: { [weak self] in
                self?.hide()
                self?.onOpen()
            },
            onDismiss: { [weak self] in self?.hide() },
            onHover: { [weak self] isHovering in
                guard let self else { return }
                isHovered = isHovering
                // A ticked bubble is already closing, and the pointer must not delay it.
                if !isTicked { scheduleHide() }
            },
            onTick: { [weak self] isTicked in
                self?.isTicked = isTicked
                // Without the task's text there is no line, see `BubbleView`.
                if isTicked, !hidesText { self?.logNextTask() }
                self?.scheduleHide()
            },
            onHeightChange: { [weak self] in self?.bubble.resize(to: $0) })
        isHovered = false
        isTicked = false
        bubble.show(view, on: screen)
        lastReset = Date()
        scheduleHide()
        Log.reminder.info("Shown for \(task.id, privacy: .public), text hidden: \(hidesText)")
    }

    /// Logs what the bubble says comes next, without the task's text.
    private func logNextTask() {
        guard let next = model.currentTask else {
            Log.reminder.info("Ticked, showing all done")
            return
        }
        Log.reminder.info("Ticked, showing next \(next.id, privacy: .public)")
    }

    /// Hides the bubble after the display time, replacing any earlier schedule. The pointer keeps an
    /// open task's bubble visible. A ticked one closes anyway: the pointer is still there from the
    /// click, and there is nothing left to do.
    private func scheduleHide() {
        hideTask?.cancel()
        if isHovered && !isTicked { return }
        let delay = isTicked ? Self.tickedDisplayTime : Self.displayTime
        Log.reminder.info("Hiding in \(delay) s, ticked: \(self.isTicked)")
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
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
