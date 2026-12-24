// BubbleView.swift
// Purpose: the reminder bubble's content: the current task and its checkbox.
import MendoCore
import SwiftUI

struct BubbleView: View {
    let model: AppModel
    /// Fixed when the bubble appears, so ticking it does not switch to the next task.
    let task: TaskItem
    let onOpen: () -> Void
    let onHover: (Bool) -> Void

    /// Shared by the text and the checkbox, which is centered on it.
    private static let fontSize: CGFloat = 14

    private var isTicked: Bool {
        // Once the delay has passed the task is off the list, but the bubble is still fading.
        model.pendingTicks.contains(task.id) || !model.session.tasks.contains { $0.id == task.id }
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Checkbox(mark: isTicked ? .finished : .open) { model.toggleTick(task.id) }
                .centeredOnFirstLine(fontSize: Self.fontSize)
            TaskText(
                text: task.text, font: .system(size: Self.fontSize, weight: .semibold),
                isTicked: isTicked
            )
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(width: 280)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .onHover(perform: onHover)
        .background { PanelBackground() }
        .fixedSize(horizontal: false, vertical: true)
    }
}
