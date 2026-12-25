// CountIcon.swift
// Purpose: draws the number of open tasks inside Mendo's menu bar icon.
// Constraint: the inside of the logo is about 10 points wide, so two digits is the most that fits.
import AppKit

enum CountIcon {
    /// The counts that fit inside the logo.
    static let range = 1...99

    /// Draws a count inside the logo. Drawn in code, because 99 image files would be hard to maintain.
    /// - Parameters:
    ///   - count: open tasks, within `range`.
    ///   - logo: the empty logo.
    /// - Returns: a template image, which macOS colors to suit the menu bar.
    static func image(count: Int, logo: NSImage) -> NSImage {
        // Drawn again for each screen, so it stays sharp on all of them.
        let image = NSImage(size: logo.size, flipped: false) { bounds in
            logo.draw(in: bounds)
            draw(count, centeredIn: bounds)
            return true
        }
        image.isTemplate = true
        return image
    }

    /// Draws the digits in the middle of the logo.
    /// - Parameters:
    ///   - count: the number to draw.
    ///   - bounds: the logo's bounds.
    private static func draw(_ count: Int, centeredIn bounds: CGRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        // Sized to leave some space around the digits. Two only fit in a smaller, narrower font.
        let font: NSFont =
            count < 10
            ? .systemFont(ofSize: 10, weight: .bold)
            : .systemFont(ofSize: 7.5, weight: .bold, width: .condensed)
        let line = CTLineCreateWithAttributedString(
            NSAttributedString(string: "\(count)", attributes: [.font: font]))
        // Centers the visible shape of the digits. The line's own box has room for letters like "g",
        // which would leave the digits too high.
        let shape = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        // By default, text snaps down to whole pixels. At this size, the digits would look too low.
        context.setAllowsFontSubpixelQuantization(false)
        context.setShouldSubpixelQuantizeFonts(false)
        context.setAllowsFontSubpixelPositioning(true)
        context.setShouldSubpixelPositionFonts(true)
        context.textPosition = CGPoint(x: bounds.midX - shape.midX, y: bounds.midY - shape.midY)
        CTLineDraw(line, context)
    }
}
