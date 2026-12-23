// TaskListView.swift
// Purpose: today's tasks with drag-to-reorder, and the field that adds new ones.
import MendoCore
import SwiftUI

struct TaskListView: View {
    @Bindable var model: AppModel
    /// Row frames in the "list" coordinate space, used to find where a dragged row belongs.
    @State private var rowFrames: [UUID: CGRect] = [:]
    @FocusState private var isInputFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !model.session.tasks.isEmpty {
                FittingScrollView(maxHeight: model.maxListHeight) { rows }
            }
            input
        }
        .onAppear { isInputFocused = true }
        .onChange(of: model.focusRequest) { isInputFocused = true }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(model.session.tasks) { task in
                TaskRow(
                    model: model, task: task, isCurrent: task.id == model.session.currentTask?.id,
                    onDrag: { drag(task.id, pointerY: $0) },
                    onDragEnd: { model.endMove() }
                )
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .named("list"))
                } action: {
                    rowFrames[task.id] = $0
                }
            }
        }
        .coordinateSpace(.named("list"))
        .animation(.snappy(duration: 0.2), value: model.session.tasks.map(\.id))
    }

    private var input: some View {
        HStack(spacing: 4) {
            Image(systemName: "plus")
                .foregroundStyle(.secondary)
                .frame(width: 22)
            TextField("Add a task", text: $model.draft)
                .textFieldStyle(.plain)
                .focused($isInputFocused)
                .onChange(of: isInputFocused) { _, isFocused in if isFocused { moveCaretToEnd() } }
                .onSubmit {
                    model.addDraft()
                    // Submitting drops the focus. Take it back for the next task.
                    model.requestInputFocus()
                }
        }
        .font(.system(size: 13))
        // Lines the plus sign up with the checkboxes, after the space kept for the drag handle.
        .padding(.leading, 22)
        .padding(.trailing, 12)
        .padding(.bottom, 12)
    }

    /// Moves the dragged row when the pointer reaches another position.
    /// - Parameters:
    ///   - id: the dragged task.
    ///   - pointerY: the pointer's vertical position in the list.
    private func drag(_ id: UUID, pointerY: CGFloat) {
        let ids = model.session.tasks.map(\.id)
        let frames = ids.compactMap { rowFrames[$0] }
        // A row that was just added may not have been measured yet.
        guard let index = ids.firstIndex(of: id), frames.count == ids.count else { return }
        let target = ReorderRule.target(from: index, pointerY: pointerY, frames: frames)
        if target != index { model.move(id, to: target) }
    }
}

/// Scroll view that is as tall as its content, up to a limit.
struct FittingScrollView<Content: View>: View {
    let maxHeight: CGFloat
    @ViewBuilder let content: Content
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            content.onGeometryChange(for: CGFloat.self) {
                $0.size.height
            } action: {
                contentHeight = $0
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(contentHeight, maxHeight))
    }
}
