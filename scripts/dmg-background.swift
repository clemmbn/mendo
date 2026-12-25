// dmg-background.swift: draw the background picture of the .dmg window.
// Usage: swift scripts/dmg-background.swift <output.png>, which release.sh does.
// Constraints: Finder draws the icons and their names (in black) on top, so the picture stays light
// and leaves those places calm. Finder shows white around the picture when the window is larger,
// so the picture extends far beyond the window: enlarging it reveals more of the pattern.
import AppKit

/// Picture size in points. It has twice as many pixels, at 144 dpi, for Retina screens.
let size = CGSize(width: 1600, height: 1000)
/// Width in points of the window as it opens, at the top left of the picture: the text is centered on it.
let windowWidth: CGFloat = 600
/// Centers of the two icons, from the top left. Keep equal to icon_locations in dmg-settings.py.
let iconCenters = [CGPoint(x: 160, y: 176), CGPoint(x: 440, y: 176)]

/// SplitMix64, a small seeded generator: the layout looks random but every release gets the same one.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Build an opaque sRGB color from a 0xRRGGBB value, with an optional alpha (0 to 1).
func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
        blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

/// Scatter faint checkbox outlines, some of them ticked, over the whole picture.
func drawCheckboxes() {
    // Change this number to get another arrangement.
    var random = SeededGenerator(state: 7)
    var placed: [(center: CGPoint, side: CGFloat)] = []
    // Rejection sampling: try random places and keep those that touch no earlier box.
    // Simpler than a true Poisson-disk algorithm, and fast enough for one small picture.
    for _ in 0..<40000 {
        let side = CGFloat.random(in: 13...34, using: &random)
        let center = CGPoint(
            x: .random(in: -10...size.width + 10, using: &random),
            y: .random(in: -10...size.height + 10, using: &random))
        let angle = CGFloat.random(in: -28...28, using: &random)
        let alpha = CGFloat.random(in: 0.06...0.14, using: &random)
        let ticked = Double.random(in: 0...1, using: &random) < 0.25
        guard
            placed.allSatisfy({
                hypot($0.center.x - center.x, $0.center.y - center.y)
                    > ($0.side + side) * 0.72 + 7
            })
        else { continue }
        placed.append((center, side))

        NSGraphicsContext.saveGraphicsState()
        let move = NSAffineTransform()
        move.translateX(by: center.x, yBy: center.y)
        move.rotate(byDegrees: angle)
        move.concat()
        color(0xF47A1C, alpha).setStroke()
        let box = NSBezierPath(
            roundedRect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side),
            xRadius: side * 0.27, yRadius: side * 0.27)
        // Same proportions as the box in the app icon.
        box.lineWidth = side * 0.13
        box.stroke()
        if ticked {
            let tick = NSBezierPath()
            tick.move(to: CGPoint(x: -side * 0.2, y: side * 0.02))
            tick.line(to: CGPoint(x: -side * 0.05, y: side * 0.17))
            tick.line(to: CGPoint(x: side * 0.21, y: -side * 0.16))
            tick.lineWidth = side * 0.12
            tick.lineCapStyle = .round
            tick.lineJoinStyle = .round
            tick.stroke()
        }
        NSGraphicsContext.restoreGraphicsState()
    }
    print("[background] checkboxes drawn: \(placed.count)")
}

/// Lay a soft cream ellipse of the given size over the checkboxes, so that what goes on top of it stays
/// easy to read.
func drawCalmSpot(center: CGPoint, width: CGFloat, height: CGFloat) {
    NSGraphicsContext.saveGraphicsState()
    let move = NSAffineTransform()
    move.translateX(by: center.x, yBy: center.y)
    move.scaleX(by: 1, yBy: height / width)
    move.concat()
    NSGradient(
        colorsAndLocations: (color(0xFFF6EC, 0.95), 0), (color(0xFFF6EC, 0.85), 0.55),
        (color(0xFFF6EC, 0), 1))!
        .draw(fromCenter: .zero, radius: 0, toCenter: .zero, radius: width / 2, options: [])
    NSGraphicsContext.restoreGraphicsState()
}

/// Draw one line of text centered in the window, its top at `top`, in the system font with the given
/// size, weight and color.
func drawText(_ text: String, top: CGFloat, size fontSize: CGFloat, weight: NSFont.Weight, _ textColor: NSColor) {
    let line = NSAttributedString(
        string: text,
        attributes: [
            .font: NSFont.systemFont(ofSize: fontSize, weight: weight), .foregroundColor: textColor,
        ])
    line.draw(at: CGPoint(x: (windowWidth - line.size().width) / 2, y: top))
}

/// Draw the arrow that points from the app to the Applications folder.
func drawArrow() {
    let y = iconCenters[0].y
    let arrow = NSBezierPath()
    arrow.move(to: CGPoint(x: 268, y: y))
    arrow.line(to: CGPoint(x: 332, y: y))
    arrow.move(to: CGPoint(x: 318, y: y - 13))
    arrow.line(to: CGPoint(x: 332, y: y))
    arrow.line(to: CGPoint(x: 318, y: y + 13))
    arrow.lineWidth = 4.5
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    color(0xF47A1C).setStroke()
    arrow.stroke()
}

guard CommandLine.arguments.count == 2 else {
    print("[background] FAILED: usage: swift dmg-background.swift <output.png>")
    exit(1)
}
let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .calibratedRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    .retagging(with: .sRGB)!
bitmap.size = size
let base = NSGraphicsContext(bitmapImageRep: bitmap)!
// Flip the drawing so that y grows downward, as in Finder's icon positions.
base.cgContext.translateBy(x: 0, y: size.height)
base.cgContext.scaleBy(x: 1, y: -1)
NSGraphicsContext.current = NSGraphicsContext(cgContext: base.cgContext, flipped: true)

color(0xFFF6EC).setFill()
CGRect(origin: .zero, size: size).fill()
drawCheckboxes()
drawCalmSpot(center: CGPoint(x: 300, y: 56), width: 400, height: 90)
for center in iconCenters {
    drawCalmSpot(center: CGPoint(x: center.x, y: center.y + 16), width: 230, height: 220)
}
drawCalmSpot(center: CGPoint(x: 300, y: iconCenters[0].y), width: 170, height: 90)
drawCalmSpot(center: CGPoint(x: 300, y: 318), width: 330, height: 64)
drawText("Drag Mendo to Applications", top: 42, size: 21, weight: .semibold, color(0x3A1F12))
drawArrow()
drawText("One current task, always in sight", top: 310, size: 13, weight: .medium, color(0x8A5A3C))

let output = CommandLine.arguments[1]
do {
    try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
    print("[background] written: \(output)")
} catch {
    print("[background] FAILED to write: \(error.localizedDescription)")
    exit(1)
}
