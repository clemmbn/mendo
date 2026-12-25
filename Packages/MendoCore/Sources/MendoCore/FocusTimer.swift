// FocusTimer.swift
// Purpose: the timer for the current task: countdown, pause, optional breaks, and extra time.
// Constraint: pure value type that never ticks. It stores when it ends rather than a number of
// seconds that decreases, so it stays exact when the Mac sleeps or a tick comes late.
import Foundation

/// A focus period, or the break that follows it.
public struct FocusTimer: Equatable, Sendable {
    /// What the timer is doing, for the menu bar icon and the views. Raw values are used in logs.
    public enum Status: String, Sendable { case focus, paused, onBreak, timeUp }

    private enum Phase { case focus, rest }

    private enum Clock: Equatable {
        case running(until: Date)
        case paused(remaining: TimeInterval)
        case timeUp
    }

    /// Lengths that can be typed, in minutes.
    public static let allowedMinutes = 1...180
    /// Lengths offered as buttons, in minutes.
    public static let presets = [5, 15, 25, 45, 60]
    public static let defaultMinutes = 25
    /// Break lengths, in minutes.
    public static let breakChoices = [5, 10, 15]
    public static let defaultBreakMinutes = 5
    /// Extra time offered once time is up, in minutes.
    public static let extensions = [2, 5, 10, 15]

    /// Length of each focus period. Extra time does not change it, so Restart gives the full time.
    public let focusMinutes: Int
    /// Length of the breaks, or nil when they are off.
    public let breakMinutes: Int?
    /// Whether the task was finished or deleted, which leaves only the break.
    public private(set) var isTaskDone = false

    private var phase = Phase.focus
    private var clock: Clock
    /// Length of the countdown in progress, in seconds.
    private var length: TimeInterval

    /// Starts a focus period.
    /// - Parameters:
    ///   - focusMinutes: its length.
    ///   - breakMinutes: length of the breaks, or nil for none.
    ///   - now: the current time.
    public init(focusMinutes: Int, breakMinutes: Int?, now: Date) {
        self.focusMinutes = focusMinutes
        self.breakMinutes = breakMinutes
        length = TimeInterval(focusMinutes * 60)
        clock = .running(until: now.addingTimeInterval(length))
    }

    // MARK: State

    public var status: Status {
        switch clock {
        case .running: phase == .focus ? .focus : .onBreak
        case .paused: .paused
        case .timeUp: .timeUp
        }
    }

    /// Whether this is a break, running, paused or over.
    public var isBreak: Bool { phase == .rest }

    /// Whether the user can start a break now: breaks are on and the focus time is up.
    public var offersBreak: Bool { phase == .focus && clock == .timeUp && breakMinutes != nil }

    /// Whether reminders stay quiet: during a break, and while the end of the timer waits for an
    /// answer.
    public var silencesReminders: Bool { phase == .rest || clock == .timeUp }

    /// When the countdown reaches zero, or nil if it is not running.
    public var end: Date? {
        guard case .running(let end) = clock else { return nil }
        return end
    }

    /// Seconds left, never negative.
    /// - Parameter now: the current time.
    public func remaining(at now: Date) -> TimeInterval {
        switch clock {
        case .running(let end): max(0, end.timeIntervalSince(now))
        case .paused(let remaining): remaining
        case .timeUp: 0
        }
    }

    /// Elapsed part of the countdown, from 0 to 1.
    /// - Parameter now: the current time.
    public func progress(at now: Date) -> Double { max(0, length - remaining(at: now)) / length }

    // MARK: Changes

    /// Ends the countdown if it has reached zero.
    /// - Parameter now: the current time.
    /// - Returns: true if time is up since this call.
    @discardableResult
    public mutating func finishIfDue(now: Date) -> Bool {
        guard let end, end <= now else { return false }
        clock = .timeUp
        return true
    }

    /// Pauses or resumes. Does nothing once time is up.
    /// - Parameter now: the current time.
    public mutating func togglePause(now: Date) {
        switch clock {
        case .running: clock = .paused(remaining: remaining(at: now))
        case .paused(let remaining): clock = .running(until: now.addingTimeInterval(remaining))
        case .timeUp: break
        }
    }

    /// Adds time to the focus or break that just ended.
    /// - Parameters:
    ///   - minutes: the extra time, counted from now.
    ///   - now: the current time.
    public mutating func extend(minutes: Int, now: Date) { run(phase, minutes: minutes, now: now) }

    /// Starts the break, if one is offered.
    /// - Parameter now: the current time.
    public mutating func startBreak(now: Date) {
        guard offersBreak, let breakMinutes else { return }
        run(.rest, minutes: breakMinutes, now: now)
    }

    /// Starts a full focus period, either again or after a break.
    /// - Parameter now: the current time.
    public mutating func startFocus(now: Date) {
        isTaskDone = false
        run(.focus, minutes: focusMinutes, now: now)
    }

    /// Tells the timer that its task was finished or deleted.
    /// - Returns: false if the timer must stop. True if the user has earned a break, offered or in
    ///   progress, which does not depend on the task.
    public mutating func taskEnded() -> Bool {
        isTaskDone = true
        return offersBreak || phase == .rest
    }

    /// Starts a countdown.
    /// - Parameters:
    ///   - phase: focus or break.
    ///   - minutes: its length.
    ///   - now: the current time.
    private mutating func run(_ phase: Phase, minutes: Int, now: Date) {
        self.phase = phase
        length = TimeInterval(minutes * 60)
        clock = .running(until: now.addingTimeInterval(length))
    }

    // MARK: Text

    /// Formats a duration as minutes and seconds, such as "24:13". Never uses hours.
    /// - Parameter seconds: the duration. Rounded up, so "0:00" means that time is really up.
    public static func clock(_ seconds: TimeInterval) -> String {
        // Dates are not exact, so a value just above a whole second must not count as the next one.
        let total = Int(max(0, seconds - 0.001).rounded(.up))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// Reads a typed length.
    /// - Parameter text: raw input.
    /// - Returns: the minutes, or nil if this is not a whole number in `allowedMinutes`.
    public static func minutes(from text: String) -> Int? {
        guard let minutes = Int(text.trimmingCharacters(in: .whitespaces)),
            allowedMinutes.contains(minutes)
        else { return nil }
        return minutes
    }
}
