import CoreGraphics
import Foundation

/// Rules and geometry for folded icon groups and window pills.
///
/// Folded, the items overlap in short diagonals, like a pile of record
/// sleeves: each one a step to the right, descending over `diagonalLength`
/// items, then starting again. Unfolded (pointer over the stack) they sit
/// side by side.
enum FoldedStackLayout {
    /// Fewer items than this stay inline instead of forming a stack.
    static let minimumCount = 2
    /// Horizontal distance between neighbouring pins when folded.
    static let foldedStep: CGFloat = 9
    /// Items per diagonal (at least 2).
    static let diagonalLength = 3
    /// Height difference between the first and the last pin of a diagonal.
    static let pinRise: CGFloat = 8
    /// How far a folded pill reaches over the folded pill before it.
    static let pillOverlap: CGFloat = 15
    /// Height difference within a diagonal of folded pills.
    static let pillRise: CGFloat = 6
    /// The pointer must rest on an icon stack this long before it unfolds.
    static let hoverIntentDelay: TimeInterval = 0.13
    /// Crowded pill rows need a more deliberate pause before they expand.
    static let pillHoverIntentDelay: TimeInterval = 0.35
    /// An expanded pill row or pin stack stays open this long after the pointer
    /// leaves it, so the pointer can overshoot (even out of the bar) and come back.
    static let pillFoldIntentDelay: TimeInterval = 2.5

    // MARK: Pins

    static func isStacked(idleCount: Int) -> Bool {
        idleCount >= minimumCount
    }

    /// Indexes of the pins drawn in the stack: only idle ones by default,
    /// or every pin when running pins are included too.
    static func stackedIndexes(isRunning: [Bool], includesRunning: Bool = false) -> [Int] {
        let candidates = isRunning.indices.filter { includesRunning || !isRunning[$0] }
        return isStacked(idleCount: candidates.count) ? candidates : []
    }

    /// Indexes of the pins drawn outside the stack, in their original order.
    static func inlineIndexes(isRunning: [Bool], includesRunning: Bool = false) -> [Int] {
        let stacked = stackedIndexes(isRunning: isRunning, includesRunning: includesRunning)
        return stacked.isEmpty
            ? Array(isRunning.indices)
            : isRunning.indices.filter { !stacked.contains($0) }
    }

    /// The pins drawn next to the pin at `index`, in drawn order: the stack
    /// or the full-size pins. Move Left/Right act within this group, so a
    /// move always changes what is drawn.
    static func moveGroup(isRunning: [Bool], index: Int, includesRunning: Bool = false) -> [Int] {
        let stacked = stackedIndexes(isRunning: isRunning, includesRunning: includesRunning)
        return stacked.contains(index)
            ? stacked
            : inlineIndexes(isRunning: isRunning, includesRunning: includesRunning)
    }

    /// Offset of the pin at `index` in the stack from the stack's leading
    /// edge and vertical center. Positive `height` is down: a diagonal
    /// starts high at the back and ends low at the front.
    static func offset(
        index: Int,
        isExpanded: Bool,
        iconSlot: CGFloat,
        foldedStep: CGFloat = FoldedStackLayout.foldedStep
    ) -> CGSize {
        guard !isExpanded else {
            return CGSize(width: CGFloat(index) * iconSlot, height: 0)
        }
        return CGSize(width: CGFloat(index) * foldedStep, height: rise(position: index, total: pinRise))
    }

    static func width(
        count: Int,
        isExpanded: Bool,
        iconSlot: CGFloat,
        foldedStep: CGFloat = FoldedStackLayout.foldedStep
    ) -> CGFloat {
        guard count > 0 else {
            return 0
        }
        let step = isExpanded ? iconSlot : foldedStep
        return CGFloat(count - 1) * step + iconSlot
    }

    // MARK: Shared

    /// Vertical offset of the item at `position` in a run of folded items,
    /// for a diagonal that spans `total` points.
    static func rise(position: Int, total: CGFloat) -> CGFloat {
        let length = max(2, diagonalLength)
        return total * (CGFloat(position % length) / CGFloat(length - 1) - 0.5)
    }

    // MARK: Pills

    /// Which pills are folded: every unfocused one while some window of the
    /// row is focused. Without a focused one, titles stay readable unless
    /// `foldsWithoutFocus` was explicitly requested.
    static func foldedFlags(
        isFrontmost: [Bool],
        isExpanded: Bool,
        foldsWithoutFocus: Bool = false
    ) -> [Bool] {
        guard !isExpanded else {
            return isFrontmost.map { _ in false }
        }
        if isFrontmost.contains(true) {
            return isFrontmost.map { !$0 }
        }
        return isFrontmost.map { _ in foldsWithoutFocus }
    }

    /// For a row where only some items are folded: each folded item's
    /// position within its run of folded neighbours (0 for the first), `nil`
    /// for items that are not folded.
    static func runPositions(isFolded: [Bool]) -> [Int?] {
        var position = 0
        return isFolded.map { folded in
            guard folded else {
                position = 0
                return nil
            }
            defer { position += 1 }
            return position
        }
    }
}
