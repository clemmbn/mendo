// TimerController.swift
// Purpose: tick once a second while the timer runs, and show a bubble when time is up.
// Constraint: the model holds the timer. This class only follows it, so any change made elsewhere,
// such as Stop in the window, also updates the bubble.
import AppKit
import MendoCore

@MainActor
final class TimerController {
    private let model: AppModel
    private let onTick: () -> Void
    private let onShow: () -> Void
    private let onOpen: () -> Void

    private let bubble = BubblePresenter()
    private var ticker: Timer?
    /// The end the ticks are aligned with. Nil when nothing is running.
    private var tickingUntil: Date?

    /// - Parameters:
    ///   - model: shared state, which holds the timer.
    ///   - onTick: called every second while the timer runs.
    ///   - onShow: called just before the bubble appears.
    ///   - onOpen: called when the bubble is clicked.
    init(
        model: AppModel, onTick: @escaping () -> Void, onShow: @escaping () -> Void,
        onOpen: @escaping () -> Void
    ) {
        self.model = model
        self.onTick = onTick
        self.onShow = onShow
        self.onOpen = onOpen
    }

    /// Matches the ticks and the bubble to the timer. Called after each change in the model.
    func sync() {
        scheduleTicks(until: model.timer?.end)
        // The window offers the same choices, and would open over the bubble.
        let needsBubble = model.timer?.status == .timeUp && !model.isWindowOpen
        guard needsBubble != bubble.isVisible else { return }
        if needsBubble { showBubble() } else { hideBubble() }
    }

    /// Ends the timer if it is due, with a sound. Safe to call at any time.
    func tick() {
        if model.finishTimerIfDue() {
            let sound = NSSound(named: "Glass")
            if sound == nil { Log.timer.error("End sound missing") }
            sound?.play()
        }
        onTick()
    }

    /// Ticks each time the number of seconds left changes.
    /// - Parameter end: when the timer reaches zero, or nil to stop ticking.
    private func scheduleTicks(until end: Date?) {
        guard end != tickingUntil else { return }
        tickingUntil = end
        ticker?.invalidate()
        ticker = nil
        guard let end else { return }
        // Aligned with the end, or the menu bar and the window would change at different moments.
        let untilNextSecond = max(0, end.timeIntervalSinceNow).truncatingRemainder(dividingBy: 1)
        let ticker = Timer(fire: Date().addingTimeInterval(untilNextSecond), interval: 1, repeats: true) {
            [weak self] _ in MainActor.assumeIsolated { self?.tick() }
        }
        ticker.tolerance = 0.05
        // Common modes: keeps ticking while a menu is open.
        RunLoop.main.add(ticker, forMode: .common)
        self.ticker = ticker
    }

    /// Shows the end-of-timer bubble, which stays until the user answers.
    private func showBubble() {
        guard let screen = ReminderController.screen else {
            Log.timer.error("Bubble not shown: no screen")
            return
        }
        onShow()
        // After a finished task, the top of the list is another task, which this end is not about.
        let task = model.timer?.isTaskDone == true ? nil : model.currentTask
        let hidesText = Preferences.hidesReminderText
        let view = TimerBubbleView(
            model: model, task: task, hidesText: hidesText, onOpen: onOpen,
            onHeightChange: { [weak self] in self?.bubble.resize(to: $0) })
        bubble.show(view, on: screen)
        Log.timer.info("Bubble shown, text hidden: \(hidesText)")
    }

    private func hideBubble() {
        bubble.hide()
        Log.timer.info("Bubble hidden")
    }
}
