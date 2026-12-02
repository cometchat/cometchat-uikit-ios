import Foundation

/// The two effects that keep Compose's pager and tab bar in step
/// (SKC:181-201), as values so they can be pinned by tests.
///
/// **Android bug #32, copied.** The pager-to-tab effect is keyed on the pager
/// state alone, so the `selectedSetIndex` it compares against is the one captured
/// when the pager first appeared (SKC:194-201). Swiping back to that first page
/// therefore never selects its tab: the tab bar keeps showing the previous set,
/// and tapping that highlighted tab selects what is already selected, so the
/// tab-to-pager effect — keyed on the selection (SKC:187-191) — never runs and the
/// pager stays where it is.
struct StickerPagerSync: Equatable {
    /// The selection when the pager first appeared — Compose's
    /// `rememberPagerState(initialPage:)` and the value its effect captured.
    let capturedSelectedIndex: Int

    init(initialSelectedIndex: Int) {
        capturedSelectedIndex = initialSelectedIndex
    }

    /// The pager settled on `page` (SKC:195-199): the set to select, or `nil`
    /// when `page` is the captured selection — even if the store's selection has
    /// moved since.
    func tabToSelect(forPage page: Int) -> Int? {
        page != capturedSelectedIndex ? page : nil
    }

    /// The selection became `selectedSetIndex` (SKC:187-191): the page to scroll
    /// to, or `nil` when the pager is already there. Runs only when the selection
    /// **changes**.
    static func pageToScroll(currentPage: Int, selectedSetIndex: Int) -> Int? {
        currentPage != selectedSetIndex ? selectedSetIndex : nil
    }
}
