// ReorderRule.swift
// Purpose: decide where a dragged row belongs, from the pointer position and the row frames.
import CoreGraphics

public enum ReorderRule {
    /// Finds the index a dragged row should move to.
    ///
    /// Rows have different heights because long text wraps. Swapping as soon as the pointer enters
    /// a neighbour would make a short row and a tall one swap back and forth. So a swap needs both:
    /// the pointer has left the dragged row for the neighbour, and it would land inside the
    /// dragged row at its new position.
    /// - Parameters:
    ///   - index: the dragged row's current index.
    ///   - pointerY: the pointer's vertical position, in the same coordinates as the frames.
    ///   - frames: every row's frame, in display order.
    /// - Returns: the target index, equal to `index` when nothing should move.
    public static func target(from index: Int, pointerY: CGFloat, frames: [CGRect]) -> Int {
        guard frames.indices.contains(index) else { return index }
        let height = frames[index].height
        let below = frames.indices.last {
            $0 > index && pointerY > max(frames[$0].minY, frames[$0].maxY - height)
        }
        let above = frames.indices.first {
            $0 < index && pointerY < min(frames[$0].maxY, frames[$0].minY + height)
        }
        return below ?? above ?? index
    }
}
