// TimerComponents.swift
// Purpose: pieces of the timer shared by the window, the list and the bubbles.
import MendoCore
import SwiftUI

/// Gives its content the current time, once a second while the timer runs.
struct CountdownReader<Content: View>: View {
    let timer: FocusTimer
    @ViewBuilder let content: (Date) -> Content

    var body: some View {
        if let end = timer.end {
            // Counted back from the end, so that updates fall exactly when the seconds change.
            let start = end.addingTimeInterval(-TimeInterval(FocusTimer.allowedMinutes.upperBound * 60))
            TimelineView(.periodic(from: start, by: 1)) { content($0.date) }
        } else {
            content(Date())
        }
    }
}

/// The time left, such as "24:13", or a short message once time is up.
struct CountdownText: View {
    let timer: FocusTimer

    var body: some View {
        if timer.status == .timeUp {
            Text("Time’s up")
        } else {
            CountdownReader(timer: timer) { Text(FocusTimer.clock(timer.remaining(at: $0))) }
                .monospacedDigit()
        }
    }
}

/// Thin bar that fills as time passes.
struct TimerProgressBar: View {
    let timer: FocusTimer

    var body: some View {
        CountdownReader(timer: timer) { now in
            Capsule()
                .fill(.primary.opacity(0.12))
                .overlay {
                    // Scaling the shape would flatten its round ends, so it is cut by a wider one.
                    GeometryReader { space in
                        Capsule()
                            .fill(Color(nsColor: .controlAccentColor))
                            .frame(width: space.size.width * timer.progress(at: now))
                    }
                }
                .clipShape(Capsule())
        }
        .frame(height: 4)
        .opacity(timer.status == .paused ? 0.5 : 1)
        .accessibilityHidden(true)
    }
}

/// Rounded button used by the timer. The system's own buttons turn grey in a window of an app that
/// is not active, which is always the case for the bubble.
struct TimerButtonStyle: ButtonStyle {
    /// Whether this is the main choice, filled with the accent color.
    var isProminent = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let fill: Color = isProminent ? Color(nsColor: .controlAccentColor) : .primary.opacity(0.09)
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .lineLimit(1)
            .foregroundStyle(isProminent ? .white : .primary)
            .frame(maxWidth: .infinity, minHeight: 26)
            .background(fill, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .contentShape(Rectangle())
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
    }
}

/// What the user can do once time is up. Shown in the bubble and in the window.
struct TimerEndActions: View {
    let model: AppModel
    let timer: FocusTimer
    /// The task this timer was for, or nil if it is already done or must not be shown.
    let task: TaskItem?

    /// Done, even during the second when the tick can still be undone.
    private var isDone: Bool { timer.isTaskDone || task.map { model.isTicked($0.id) } ?? false }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) { mainActions }
            // More time makes no sense for a finished task.
            if !(isDone && timer.offersBreak) {
                HStack(spacing: 6) {
                    ForEach(FocusTimer.extensions, id: \.self) { minutes in
                        Button("+\(minutes) min") { model.extendTimer(minutes: minutes) }
                            .buttonStyle(TimerButtonStyle())
                    }
                }
            }
        }
        // Without a break, only the undo of the tick is left, for a second. The buttons stay in
        // place so that the bubble does not shrink just before it disappears.
        .disabled(isDone && !timer.isBreak && !timer.offersBreak)
    }

    @ViewBuilder private var mainActions: some View {
        if timer.isBreak {
            // The list can be empty after the last task.
            Button("Start focus") { model.restartFocus() }
                .buttonStyle(TimerButtonStyle(isProminent: true))
                .disabled(model.currentTask == nil)
        } else if isDone, timer.offersBreak {
            startBreak(isProminent: true)
        } else {
            if let task {
                Button("Done") { model.toggleTick(task.id) }
                    .buttonStyle(TimerButtonStyle(isProminent: true))
            }
            if timer.offersBreak { startBreak(isProminent: task == nil) }
            Button("Restart") { model.restartFocus() }.buttonStyle(TimerButtonStyle())
        }
    }

    /// - Parameter isProminent: whether this is the main choice.
    private func startBreak(isProminent: Bool) -> some View {
        Button("Start break") { model.startBreak() }
            .buttonStyle(TimerButtonStyle(isProminent: isProminent))
    }
}
