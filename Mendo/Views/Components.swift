// Components.swift
// Purpose: small building blocks shared by the views.
import AppKit
import SwiftUI

/// Animations shared by the views, so that things moving together stay together.
enum Motion {
    /// Ticking: the box fills, the check is drawn and the line crosses the text.
    static let tick = Animation.easeInOut(duration: 0.35)
    /// Rows, and the height of the window and the bubbles, when their content changes.
    static let list = Animation.smooth(duration: 0.35)
}

/// Reports each step of an animated height. Measuring the view is not enough: SwiftUI only gives
/// the final height, so the window or bubble would jump there while its content is still moving.
struct HeightReporter: ViewModifier, Animatable {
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
            // Every part is always present: only values change, so SwiftUI can animate them.
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(color)
                .scaleEffect(mark == .open ? 0.5 : 1)
                .opacity(mark == .open ? 0 : 1)
                .overlay {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(color, lineWidth: 1.5)
                }
                .overlay {
                    Checkmark()
                        .trim(from: 0, to: mark == .finished ? 1 : 0)
                        .stroke(
                            .white, style: .init(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                }
                .overlay {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .opacity(mark == .unfinished ? 1 : 0)
                }
                .frame(width: 16, height: 16)
                .animation(Motion.tick, value: mark)
                // Larger than the drawing, so it is easy to hit.
                .padding(3)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var color: Color { mark == .unfinished ? .gray : accent }

    private var label: String {
        switch mark {
        case .open: "Mark as done"
        case .finished: "Done, put back on the list"
        case .unfinished: "Unfinished, put back on the list"
        }
    }
}

/// Check drawn as a line rather than a symbol, so it can be traced progressively.
private struct Checkmark: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.width * 0.27, y: rect.height * 0.53))
            path.addLine(to: CGPoint(x: rect.width * 0.43, y: rect.height * 0.69))
            path.addLine(to: CGPoint(x: rect.width * 0.73, y: rect.height * 0.33))
        }
    }
}

/// A task's text, which fades and gets crossed out from left to right when ticked.
struct TaskText: View {
    let text: String
    let font: Font
    let isTicked: Bool

    var body: some View {
        Text(text)
            .font(font)
            .opacity(isTicked ? 0.5 : 1)
            .overlay(alignment: .leading) {
                // SwiftUI cannot animate a strikethrough. So the line is an invisible copy of the
                // text, wrapped the same way, that a mask uncovers.
                Text(text)
                    .font(font)
                    .foregroundStyle(.clear)
                    .strikethrough(true, color: .secondary)
                    .mask { Rectangle().scaleEffect(x: isTicked ? 1 : 0, anchor: .leading) }
                    .accessibilityHidden(true)
            }
            .animation(Motion.tick, value: isTicked)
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

/// Whether the text cursor is on the first or last line of the field being edited. Long text wraps,
/// and the arrow keys must reach every line before leaving the field.
/// - Parameter edge: `.top` for the first line, `.bottom` for the last one.
/// - Returns: false if no text is being edited, or while an accent or input method is composing.
@MainActor
func isCaretOnLine(at edge: VerticalEdge) -> Bool {
    guard let editor = NSApp.keyWindow?.firstResponder as? NSTextView, !editor.hasMarkedText()
    else { return false }
    let caret = edge == .top ? editor.selectedRange().location : NSMaxRange(editor.selectedRange())
    let end = edge == .top ? 0 : editor.string.utf16.count
    // Compares positions on screen, because only the layout knows where the text wraps.
    let heights = [caret, end].map {
        editor.firstRect(forCharacterRange: NSRange(location: $0, length: 0), actualRange: nil).midY
    }
    return abs(heights[0] - heights[1]) < 2
}

extension View {
    /// Centers a checkbox or handle on the first line of the text next to it, in a stack aligned
    /// on `.firstTextBaseline`.
    ///
    /// The middle of a line, to the eye, is halfway up its capital letters. That height grows with
    /// the font, so it is read from the font: a fixed offset would only suit one text size.
    /// - Parameter fontSize: size of the system font used by the text. The weight does not matter,
    ///   because capitals are equally tall in all of them.
    func centeredOnFirstLine(fontSize: CGFloat) -> some View {
        let middle = NSFont.systemFont(ofSize: fontSize).capHeight / 2
        return alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + middle }
    }

    /// Handles the up and down arrows of a text field when they would leave its text.
    /// - Parameters:
    ///   - up: called on the first line. Returns false to let the field handle the key.
    ///   - down: called on the last line. Same return value.
    func onArrowsLeavingText(up: @escaping () -> Bool, down: @escaping () -> Bool) -> some View {
        onKeyPress(keys: [.upArrow, .downArrow]) { press in
            // With a modifier, arrows select text or jump, which the field does itself.
            guard press.modifiers.isDisjoint(with: [.shift, .control, .option, .command]) else {
                return .ignored
            }
            let isUp = press.key == .upArrow
            guard isCaretOnLine(at: isUp ? .top : .bottom) else { return .ignored }
            return (isUp ? up() : down()) ? .handled : .ignored
        }
    }
}
