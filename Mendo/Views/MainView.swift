// MainView.swift
// Purpose: the main window's content: header, then today's list, the history or the timer, then any
// error.
import SwiftUI

struct MainView: View {
    let model: AppModel
    /// Reports the height the window must have, on every frame while it is changing.
    let onHeightChange: (CGFloat) -> Void

    static let width: CGFloat = 340

    /// The content's height, animated when it changes. 0 until the first measure.
    @State private var height: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            header
            switch model.page {
            case .today: TaskListView(model: model)
            case .history: HistoryView(model: model)
            case .timer: TimerView(model: model)
            }
            if let message = model.message { errorBar(message) }
        }
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) {
            $0.size.height
        } action: { newHeight in
            // Nobody sees a closed window, and it must open at its final size.
            let isVisibleChange = height > 0 && model.isWindowOpen
            withAnimation(isVisibleChange ? Motion.list : nil) { height = newHeight }
        }
        .modifier(HeightReporter(height: height, report: onHeightChange))
        // While growing, the content is taller than the window. The minimum lets it overflow at
        // the bottom. Without it, SwiftUI would center it and the header would jump.
        .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        // Fills the window rather than the content, so its rounded corners always match the
        // window's edge. Clicking an empty area saves the edit in progress.
        .background {
            PanelBackground().onTapGesture {
                model.commitEdit()
                model.requestInputFocus()
            }
        }
    }

    private var isToday: Bool { model.page == .today }

    private var title: String {
        switch model.page {
        case .today: "Today"
        case .history: "History"
        case .timer: "Timer"
        }
    }

    /// The page's name, with a button to the history or back to today's list.
    private var header: some View {
        HStack {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                model.show(isToday ? .history : .today)
            } label: {
                Image(systemName: isToday ? "archivebox" : "chevron.backward")
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help(isToday ? "History" : "Back to today")
            .accessibilityLabel(isToday ? "History" : "Back to today")
        }
        .padding(.leading, 14)
        .padding(.trailing, 10)
        .padding(.top, 8)
    }

    /// Error message with a button to dismiss it.
    /// - Parameter message: the text to show.
    private func errorBar(_ message: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(message).frame(maxWidth: .infinity, alignment: .leading)
            Button("Dismiss") { model.message = nil }.buttonStyle(.link)
        }
        .font(.system(size: 11))
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }
}

/// Reports each step of an animated height. Measuring the view is not enough: SwiftUI only gives
/// the final height, so the window would jump there while the rows are still moving.
private struct HeightReporter: ViewModifier, Animatable {
    var height: CGFloat
    let report: (CGFloat) -> Void

    /// Set by SwiftUI to every value between the old and the new height.
    var animatableData: CGFloat {
        get { height }
        set { height = newValue }
    }

    func body(content: Content) -> some View {
        content.onChange(of: height, initial: true) { _, height in report(height) }
    }
}
