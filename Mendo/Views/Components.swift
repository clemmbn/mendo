// Components.swift
// Purpose: small building blocks shared by the views.
import AppKit
import SwiftUI

/// Rounded square checkbox, in the Mac's accent color.
struct Checkbox: View {
    /// Open: outline. Finished: accent fill and check. Unfinished: grey fill and cross.
    enum Mark { case open, finished, unfinished }

    let mark: Mark
    let action: () -> Void

    // controlAccentColor rather than Color.accentColor: it follows System Settings directly and
    // does not turn grey when another app is active.
    private let accent = Color(nsColor: .controlAccentColor)

    var body: some View {
        Button(action: action) {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(fill)
                .overlay {
                    if mark == .open {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .strokeBorder(accent, lineWidth: 1.5)
                    } else {
                        Image(systemName: mark == .finished ? "checkmark" : "xmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 16, height: 16)
                // Larger than the drawing, so it is easy to hit.
                .padding(3)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var fill: Color {
        switch mark {
        case .open: .clear
        case .finished: accent
        case .unfinished: .gray
        }
    }

    private var label: String {
        switch mark {
        case .open: "Mark as done"
        case .finished: "Done, put back on the list"
        case .unfinished: "Unfinished, put back on the list"
        }
    }
}

/// Translucent system background with rounded corners.
struct PanelBackground: NSViewRepresentable {
    /// Creates the effect view. It stays active because the panel floats above other apps.
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        view.wantsLayer = true
        view.layer?.cornerRadius = 14
        view.layer?.cornerCurve = .continuous
        view.layer?.masksToBounds = true
        return view
    }

    /// Nothing to update: the material follows light and dark mode by itself.
    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// Puts the text cursor after the last character of the field that has the keyboard focus.
/// macOS selects a field's whole text when it takes the focus, so the next key would erase it.
@MainActor
func moveCaretToEnd() {
    // Deferred until AppKit has moved the focus and made its selection.
    DispatchQueue.main.async {
        guard let editor = NSApp.keyWindow?.firstResponder as? NSTextView else { return }
        editor.setSelectedRange(NSRange(location: editor.string.utf16.count, length: 0))
    }
}
