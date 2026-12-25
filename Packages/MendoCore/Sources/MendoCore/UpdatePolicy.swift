// UpdatePolicy.swift
// Purpose: decide whether a downloaded update may be installed now.
// Constraint: pure function of its inputs, so every reason to wait can be tested. Installing restarts
// Mendo, so it must never lose something that is not saved, or close something in use.
import Foundation

public enum UpdatePolicy {
    /// What the decision depends on.
    public struct Context: Sendable {
        /// Whether "Update automatically" is on.
        public var isAutomatic: Bool
        public var isWindowOpen: Bool
        public var isSettingsOpen: Bool
        /// Whether a timer or break is active. It is not saved.
        public var hasTimer: Bool
        /// Whether the user paused reminders. The pause is not saved.
        public var areRemindersPaused: Bool
        public var isReminderVisible: Bool
        /// Whether a ticked task is still waiting to move to the history.
        public var hasPendingTicks: Bool

        public init(
            isAutomatic: Bool, isWindowOpen: Bool, isSettingsOpen: Bool, hasTimer: Bool,
            areRemindersPaused: Bool, isReminderVisible: Bool, hasPendingTicks: Bool
        ) {
            self.isAutomatic = isAutomatic
            self.isWindowOpen = isWindowOpen
            self.isSettingsOpen = isSettingsOpen
            self.hasTimer = hasTimer
            self.areRemindersPaused = areRemindersPaused
            self.isReminderVisible = isReminderVisible
            self.hasPendingTicks = hasPendingTicks
        }
    }

    /// The outcome, with the reason when the update waits. Raw values are used in logs.
    public enum Decision: String, Sendable {
        case install, turnedOff, windowOpen, settingsOpen, timer, remindersPaused, reminderVisible
        case tickPending
    }

    /// Decides whether to install now.
    /// - Parameter context: the current situation.
    /// - Returns: `.install`, or the first reason to wait.
    public static func decide(_ context: Context) -> Decision {
        // The user may turn updates off after one was downloaded.
        guard context.isAutomatic else { return .turnedOff }
        if context.isWindowOpen { return .windowOpen }
        if context.isSettingsOpen { return .settingsOpen }
        if context.hasTimer { return .timer }
        if context.areRemindersPaused { return .remindersPaused }
        if context.isReminderVisible { return .reminderVisible }
        if context.hasPendingTicks { return .tickPending }
        return .install
    }
}
