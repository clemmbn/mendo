// BubbleView.swift
// Purpose: the reminder bubble's content: the current task, its checkbox, the time left if a timer is
// active, and a close button. Or, if the user hides task text, a general message instead of the task.
// Also holds the parts shared with the end-of-timer bubble.
import MendoCore
import SwiftUI

struct BubbleView: View {
    let model: AppModel
    /// Fixed when the bubble appears, so ticking it does not switch to the next task.
    let task: TaskItem
    /// Leaves out the task's text, for people who share their screen. Hiding the window from screen
    /// sharing instead (`NSWindow.sharingType`) is not reliable since macOS 15, so the text must not
    /// be drawn at all. Fixed when the bubble appears, because the panel is sized for its content.
    let hidesText: Bool
    /// The timer when the bubble appeared, if any. Decides whether its row is there, for the same
    /// reason. The row then follows the model, for example when the timer is paused.
    let timer: FocusTimer?
    let onOpen: () -> Void
    let onDismiss: () -> Void
    let onHover: (Bool) -> Void
    /// Called when the task is ticked, or the tick undone.
    let onTick: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            BubbleHeader(title: hidesText ? "Reminder" : "Current task", onDismiss: onDismiss)
            if hidesText {
                // No checkbox: nobody should tick off a task they cannot read. A click on the
                // bubble still opens the list.
                BubbleTitle(text: "Time for your current task")
            } else {
                BubbleTask(model: model, task: task)
            }
            if let timer { timerRow(model.timer ?? timer) }
        }
        .bubbleLayout()
        .onTapGesture(perform: onOpen)
        .onHover(perform: onHover)
        .onChange(of: model.isTicked(task.id)) { _, isTicked in onTick(isTicked) }
    }

    /// The time left, next to a bar that fills up.
    /// - Parameter timer: the timer to show.
    private func timerRow(_ timer: FocusTimer) -> some View {
        HStack(spacing: 10) {
            TimerProgressBar(timer: timer)
            if timer.status == .paused { Image(systemName: "pause.fill").accessibilityLabel("Paused") }
            CountdownText(timer: timer)
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(.secondary)
        // Under the task's text, or under the message when there is no checkbox.
        .padding(.leading, hidesText ? 3 : BubbleTask.textInset)
        .padding(.trailing, 6)
        .padding(.top, 4)
        // The timer was stopped while the bubble was visible.
        .opacity(model.timer == nil ? 0 : 1)
    }
}

/// Says what a bubble is about, with a button to close it.
struct BubbleHeader: View {
    let title: String
    let onDismiss: () -> Void

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                // Lines up with the drawn checkbox, which has some clickable space around it.
                .padding(.leading, 3)
            Spacer()
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Dismiss")
            .accessibilityLabel("Dismiss")
        }
    }
}

/// A task and its checkbox, in a bubble.
struct BubbleTask: View {
    let model: AppModel
    let task: TaskItem

    /// Shared by the text and the checkbox, which is centered on it.
    static let fontSize: CGFloat = 17
    private static let spacing: CGFloat = 8
    /// Where the text starts: after the checkbox, 22 points wide, and the space next to it.
    static let textInset: CGFloat = 22 + spacing

    var body: some View {
        let isTicked = model.isTicked(task.id)
        HStack(alignment: .firstTextBaseline, spacing: Self.spacing) {
            Checkbox(mark: isTicked ? .finished : .open) { model.toggleTick(task.id) }
                .centeredOnFirstLine(fontSize: Self.fontSize)
            TaskText(
                text: task.text, font: .system(size: Self.fontSize, weight: .semibold),
                isTicked: isTicked
            )
            .lineLimit(3)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A message in place of the task, in the same size.
struct BubbleTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: BubbleTask.fontSize, weight: .semibold))
            // Lines up with the header.
            .padding(.leading, 3)
    }
}

extension View {
    /// Gives a bubble's content its margins, width and background.
    func bubbleLayout() -> some View {
        padding(.leading, 14)
            .padding(.trailing, 12)
            .padding(.top, 10)
            .padding(.bottom, 16)
            .frame(width: 380)
            .contentShape(Rectangle())
            .background { PanelBackground() }
            .fixedSize(horizontal: false, vertical: true)
    }
}
