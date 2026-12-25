// TimerBubbleView.swift
// Purpose: the bubble shown when time is up: the task with its checkbox, and what to do next.
import MendoCore
import SwiftUI

struct TimerBubbleView: View {
    let model: AppModel
    /// Fixed when the bubble appears, so finishing it does not switch to the next task. Nil if it
    /// was already finished.
    let task: TaskItem?
    /// Leaves out the task, for people who share their screen. See `BubbleView`.
    let hidesText: Bool
    let onOpen: () -> Void
    /// Reports the content's height, which changes once the task is done.
    let onHeightChange: (CGFloat) -> Void
    /// Last known timer, so that the content does not vanish while the bubble fades out.
    @State private var lastTimer: FocusTimer?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let timer = model.timer ?? lastTimer {
                BubbleHeader(title: timer.isBreak ? "Break" : "Timer", onDismiss: model.stopTimer)
                content(timer)
                TimerEndActions(model: model, timer: timer, task: hidesText ? nil : task)
                    .padding(.leading, 3)
                    .padding(.top, 6)
            }
        }
        .onChange(of: model.timer, initial: true) { _, timer in
            // Only the state this bubble is about, not the countdown that follows it.
            if let timer, timer.status == .timeUp { lastTimer = timer }
        }
        .bubbleLayout()
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }, action: onHeightChange)
        .onTapGesture(perform: onOpen)
    }

    /// Says what has ended. A focus period shows its task, like a reminder does.
    /// - Parameter timer: the timer that ended.
    @ViewBuilder private func content(_ timer: FocusTimer) -> some View {
        if timer.isBreak {
            BubbleTitle(text: "Your break is over")
        } else if let task, !hidesText {
            BubbleTask(model: model, task: task)
            Text("Time’s up")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.leading, BubbleTask.textInset)
        } else {
            BubbleTitle(text: timer.isTaskDone ? "Task done. Time for a break?" : "Time’s up")
        }
    }
}
