import CoreGraphics

/// Kotlin's scroll ↔ tab rules (`EmojiKeyBoardView.kt:106-130`), as values so tests can pin
/// them, plus the grid's v5 geometry they are computed over.
struct EmojiScrollSync: Equatable {

    /// Scroll → tab (KV:114-116; android-bugs.md EK13): the **last** visible section's tab is
    /// selected — or `nil` when it already is.
    static func tabToSelect(lastVisibleSection: Int, current: Int) -> Int? {
        lastVisibleSection != current ? lastVisibleSection : nil
    }

    /// Tab → scroll (KV:121-124; EK14): the section to scroll to its top, or `nil` while the
    /// grid is scrolling — a tap during a fling only recolours the tab. Re-tapping the
    /// selected tab is `TabLayout`'s `onTabReselected`, a no-op.
    static func sectionToScroll(tapped: Int, isScrolling: Bool, current: Int) -> Int? {
        guard !isScrolling, tapped != current else { return nil }
        return tapped
    }

    // MARK: - Geometry

    /// Cells per row in a grid `width` wide: as many 30 pt cells 10 apart as fit between the
    /// 15 pt insets — v5's flow layout, not Android's fixed 8 (EK-N1).
    static func columns(width: CGFloat) -> Int {
        let m = EmojiKeyboardMetrics.self
        let usable = width - m.gridInsets.leading - m.gridInsets.trailing
        return max(1, Int(((usable + m.cellSpacing) / (m.cellSize + m.cellSpacing)).rounded(.down)))
    }

    /// One section's height: its header, the insets and its rows of cells.
    static func sectionHeight(emojiCount: Int, width: CGFloat,
                              headerHeight: CGFloat = EmojiKeyboardMetrics.headerHeight) -> CGFloat {
        let m = EmojiKeyboardMetrics.self
        let cols = columns(width: width)
        let rows = (emojiCount + cols - 1) / cols
        let cells = rows > 0 ? CGFloat(rows) * m.cellSize + CGFloat(rows - 1) * m.cellSpacing : 0
        return headerHeight + m.gridInsets.top + cells + m.gridInsets.bottom
    }

    /// The last section with any part above `visibleMaxY` — Kotlin's
    /// `findLastVisibleItemPosition` over sections of the given emoji counts.
    static func lastVisibleSection(counts: [Int], width: CGFloat, visibleMaxY: CGFloat,
                                   headerHeight: CGFloat = EmojiKeyboardMetrics.headerHeight) -> Int {
        var top: CGFloat = 0
        var last = 0
        for (index, count) in counts.enumerated() {
            if top < visibleMaxY { last = index } else { break }
            top += sectionHeight(emojiCount: count, width: width, headerHeight: headerHeight)
        }
        return last
    }
}
