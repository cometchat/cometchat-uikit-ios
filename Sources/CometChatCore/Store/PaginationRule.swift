import Foundation

/// When the list asks for another page — the live rule of Compose's pagination
/// `LaunchedEffect` (`CometChatMessageList.kt:1387-1411`), as one pure function
/// (CometChatCore.md §3, plan D2). Both SwiftUI scroll callbacks call it; the view debounces
/// 100 ms first, as Compose does.
///
/// Not Compose's public `PaginationDecision` (never called, reverse-layout semantics): that
/// surface is copied inert into `CometChatUI` for API parity (android-bugs.md N18).
public enum PaginationRule {

    /// Compose's live literal (`CometChatMessageList.kt:1402`, `:1407`) — not the inert
    /// `PAGINATION_THRESHOLD`.
    public static let threshold = 5

    /// - Parameters:
    ///   - firstVisibleIndex, lastVisibleIndex: row indexes on screen, separators included,
    ///     over `total` rows in chronological order (index 0 the oldest).
    ///   - olderSuppressed: a main-list agent chat without `loadLastAgentConversation` never
    ///     pages back (`isAgentChat && effectiveParentMessageId <= 0 && !loadLastAgentConversation`,
    ///     `:1400-1402`).
    ///   - inFlight: Android's single `isInProgress` flag guards **both** directions — an older
    ///     fetch blocks a newer one and the reverse (android-bugs.md L20).
    /// - Returns: older first when near the top; otherwise newer when near the bottom; `nil`
    ///   while any fetch is in flight or the list is empty.
    public static func decide(firstVisibleIndex: Int, lastVisibleIndex: Int, total: Int,
                              hasOlder: Bool, hasNewer: Bool, olderSuppressed: Bool,
                              inFlight: Bool) -> PaginationDirection? {
        guard !inFlight, total > 0 else { return nil }
        if firstVisibleIndex <= threshold && hasOlder && !olderSuppressed { return .older }
        if lastVisibleIndex >= total - threshold && hasNewer { return .newer }
        return nil
    }
}
