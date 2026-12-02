import Foundation

/// The option menu's split, shared by both toolkits so their menus cannot disagree. Two shapes:
///
/// - ``split(_:)`` — **the Kit's own menus** (plan D11, reversed 2026-11-25): the first
///   ``maxVisibleOptions`` options, then "More", which expands the rest in place inside the same
///   card and collapses them again. No pages and no "Back".
/// - ``paginate(_:maxVisible:)`` — **the paged shape**, Android's `MessageOptionsPaginator`
///   (`chatuikit-core/…/utils/MessageOptionsPaginator.kt:22-97`), kept for a menu that turns pages
///   as Android's does.
///
/// Paged: up to ``maxVisibleOptions`` options fit one page with no navigation. Otherwise page 1 is
/// the first ``maxVisibleOptions`` options and "More"; a middle page is one fewer and "More" and
/// "Back"; the last page is the rest and "Back". Pages reference source indexes, so each toolkit
/// maps an item to its own row. With the default lists it is at most two pages, but nothing
/// assumes two.
public enum MessageOptionsPaginator {

    /// How many options show before "More" is added (`MessageOptionsPaginator.kt:25`) — the first
    /// page's cap in the paged shape, the collapsed card's in the in-place one.
    public static let maxVisibleOptions = 6

    /// A position on a page.
    public enum Slot: Hashable, Sendable {
        /// A real option, by its index in the source list.
        case item(Int)
        /// Advances to the next page.
        case more
        /// Returns to the previous page.
        case back
    }

    /// The in-place shape: the options the menu shows at once, and the ones "More" expands under
    /// it. With ``maxVisibleOptions`` options or fewer everything is in `first`, `overflow` is
    /// empty and the menu has no "More" row.
    ///
    /// The options come back as they went in, in order — "More" is the menu's own row, never an
    /// element of either list, and this shape has no "Back".
    ///
    /// ```swift
    /// let (first, overflow) = MessageOptionsPaginator.split(options)
    /// // Draw `first`; when `overflow` is not empty, a "More" row that reveals it.
    /// ```
    public static func split<Option>(_ options: [Option]) -> (first: [Option], overflow: [Option]) {
        (Array(options.prefix(maxVisibleOptions)), Array(options.dropFirst(maxVisibleOptions)))
    }

    /// The paged shape: splits `size` options into pages; always at least one page, possibly empty.
    ///
    /// **One divergence from Android** (android-bugs.md): with `maxVisible == 1` and three or
    /// more options, Android's middle page takes `maxVisible − 1 = 0` options and the loop never
    /// advances — `paginate` hangs (`MessageOptionsPaginator.kt:83-89`). A hang cannot be pinned by
    /// a test, so it is not copied: a cap of 1 is treated as 2, the smallest cap that terminates.
    /// Every other cap pages exactly as Android's.
    ///
    /// - Precondition: `maxVisible >= 1`, Android's `require` (`:56`).
    public static func paginate(_ size: Int, maxVisible: Int = maxVisibleOptions) -> [[Slot]] {
        precondition(maxVisible >= 1, "maxVisible must be >= 1")
        let cap = max(maxVisible, 2)
        // Fits on a single page — no navigation rows.
        guard size > cap else { return [(0..<max(size, 0)).map(Slot.item)] }

        var pages: [[Slot]] = []
        var index = 0
        // First page: `cap` options, then "More".
        pages.append((0..<cap).map(Slot.item) + [.more])
        index = cap
        while index < size {
            let remaining = size - index
            if remaining <= cap {
                // Last page: the rest, then "Back".
                pages.append((index..<size).map(Slot.item) + [.back])
                index = size
            } else {
                // Middle page: one slot kept for "More" and one for "Back".
                let end = index + (cap - 1)
                pages.append((index..<end).map(Slot.item) + [.more, .back])
                index = end
            }
        }
        return pages
    }
}
