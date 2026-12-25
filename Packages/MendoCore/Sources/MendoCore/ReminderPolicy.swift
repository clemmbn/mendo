// ReminderPolicy.swift
// Purpose: decide whether to show the reminder bubble now.
// Constraint: pure function of its inputs, so every reason to stay quiet can be tested.
import Foundation

public enum ReminderPolicy {
    /// Without keyboard or mouse input for this long, the user counts as away (seconds).
    public static let awayAfter: TimeInterval = 5 * 60

    /// Interval choices offered in Settings, in minutes. 0 means off.
    public static let intervalChoices = [5, 10, 15, 30, 60, 0]
    public static let defaultInterval = 15

    /// What the decision depends on.
    public struct Context: Sendable {
        public var now: Date
        /// When the interval last restarted: bubble shown or main window closed.
        public var lastReset: Date
        public var intervalMinutes: Int
        public var pausedUntil: Date?
        public var isWindowOpen: Bool
        public var isListEmpty: Bool
        public var isScreenLocked: Bool
        /// Seconds since the last keyboard or mouse input.
        public var idleSeconds: TimeInterval
        /// Whether the timer is on a break, or its end is waiting for an answer.
        public var isSilencedByTimer: Bool

        public init(
            now: Date, lastReset: Date, intervalMinutes: Int, pausedUntil: Date?,
            isWindowOpen: Bool, isListEmpty: Bool, isScreenLocked: Bool, idleSeconds: TimeInterval,
            isSilencedByTimer: Bool
        ) {
            self.now = now
            self.lastReset = lastReset
            self.intervalMinutes = intervalMinutes
            self.pausedUntil = pausedUntil
            self.isWindowOpen = isWindowOpen
            self.isListEmpty = isListEmpty
            self.isScreenLocked = isScreenLocked
            self.idleSeconds = idleSeconds
            self.isSilencedByTimer = isSilencedByTimer
        }
    }

    /// The outcome, with the reason when nothing is shown. Raw values are used in logs.
    public enum Decision: String, Sendable {
        case show, off, timer, notDue, paused, windowOpen, listEmpty, screenLocked, away
    }

    /// Decides whether the bubble should appear.
    ///
    /// A skipped reminder stays due, so it appears soon after the reason ends. For example, coming
    /// back from a break shows what the user was working on.
    /// - Parameter context: the current situation.
    /// - Returns: `.show`, or the first reason not to.
    public static func decide(_ context: Context) -> Decision {
        guard context.intervalMinutes > 0 else { return .off }
        // Before the interval: the caller restarts it on this answer, so that no overdue reminder
        // appears the moment a break ends.
        if context.isSilencedByTimer { return .timer }
        let elapsed = context.now.timeIntervalSince(context.lastReset)
        guard elapsed >= TimeInterval(context.intervalMinutes * 60) else { return .notDue }
        if let pausedUntil = context.pausedUntil, context.now < pausedUntil { return .paused }
        if context.isWindowOpen { return .windowOpen }
        if context.isListEmpty { return .listEmpty }
        if context.isScreenLocked { return .screenLocked }
        if context.idleSeconds >= awayAfter { return .away }
        return .show
    }
}
