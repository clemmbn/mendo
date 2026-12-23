// MainView.swift
// Purpose: the main window's content: header, then today's list or the history, then any error.
import SwiftUI

struct MainView: View {
    let model: AppModel
    /// Reports the content's height so the window can follow it.
    let onHeightChange: (CGFloat) -> Void

    static let width: CGFloat = 340

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            header
            if model.isShowingHistory {
                HistoryView(model: model)
            } else {
                TaskListView(model: model)
            }
            if let message = model.message { errorBar(message) }
        }
        .frame(width: Self.width)
        // Behind the content: clicking an empty area saves the edit in progress.
        .background {
            PanelBackground().onTapGesture {
                model.commitEdit()
                model.requestInputFocus()
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) {
            $0.size.height
        } action: {
            onHeightChange($0)
        }
        // The window is resized after the content, so keep the content at the top meanwhile.
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var header: some View {
        HStack {
            Text(model.isShowingHistory ? "History" : "Today")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                model.toggleHistory()
            } label: {
                Image(systemName: model.isShowingHistory ? "chevron.backward" : "archivebox")
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help(model.isShowingHistory ? "Back to today" : "History")
            .accessibilityLabel(model.isShowingHistory ? "Back to today" : "History")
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
