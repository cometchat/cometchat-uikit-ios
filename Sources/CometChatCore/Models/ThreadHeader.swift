import Foundation

/// What the thread header renders — Android's two `StateFlow`s
/// (`CometChatThreadHeaderViewModel.kt:124-131`) and the bell's two inputs
/// (`CometChatThreadHeader.kt:413-417`, `:453-455`), as one value.
///
/// There is no loading, error or empty case: Android's `ThreadHeaderUIState` is declared and never
/// constructed (android-bugs.md TH-A1). The parent is handed in, so the header is either waiting for
/// one (`parent == nil`) or showing it.
public struct ThreadHeaderState: Equatable, Sendable {
    /// The parent, mapped; `nil` until a parent is set — Android's empty single-item list.
    public var parent: ChatMessage?
    /// Seeded from the parent's `replyCount`, then bumped once per reply id by every reply — v5's
    /// rule (batch plan §6.1 A6) — and never decremented.
    public var replyCount: Int
    /// Whether this user follows the thread — the parent's flag, stamped by the Kit's thread events.
    public var threadSubscribed: Bool
    /// `CometChatThreadSubscription.isAvailableForThread(parent)`: the feature is on and the parent
    /// has been sent. The bell shows only when this is true — whatever a slot or a flag says.
    public var isSubscriptionAvailable: Bool

    public init(parent: ChatMessage? = nil, replyCount: Int = 0,
                threadSubscribed: Bool = false, isSubscriptionAvailable: Bool = false) {
        self.parent = parent
        self.replyCount = replyCount
        self.threadSubscribed = threadSubscribed
        self.isSubscriptionAvailable = isSubscriptionAvailable
    }

    /// The bar's text — "0 Replies", "1 Reply", "12 Replies" (android-bugs.md TH-A15). The views
    /// render it; they never pluralise.
    public var replyCountText: String { ThreadHeaderText.replyCount(replyCount) }
}
