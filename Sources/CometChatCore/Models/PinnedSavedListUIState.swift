import Foundation

/// Android's `PinnedSavedListUIState` (`chatuikit-core/…/state/PinnedSavedListUIState.kt:8-19`):
/// the four screen states the Pinned Messages and Saved Messages lists share.
///
/// **Shipped by Saved Messages; Pinned Messages imports it** (savedmessages/plan.md §7). Android's
/// name is kept verbatim, `UI` infix included, because two components owned by two people agree
/// on it. `error` carries the Kit's ``CometChatError``, as `SearchState.error` does — not an SDK
/// object — so the pure layer can render it.
///
/// What it deliberately does not have: no paginating case (the fetch-all loop publishes once), no
/// connection case (neither list registers a connection listener), no toast or confirmation case
/// (those are values published beside the state).
public enum PinnedSavedListUIState: Equatable, Sendable {
    /// Initial, and after every `reload()` (VM `:126`).
    case loading
    /// Rows on screen.
    case content
    /// No rows.
    case empty
    /// A load failed (VM `:151`). A failed unsave never enters it (`:181-183`).
    case error(CometChatError)
}
