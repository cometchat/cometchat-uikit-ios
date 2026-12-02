import Foundation

// The reaction list's value types (reactionlist/CometChatCore.md §1). Android shows SDK
// `ReactionCount`s and `Reaction`s; the Kit maps them once, in `ReactionListMapper`, so the pure
// layer never sees the SDK and both toolkits render the same rows.

/// One tab of the reaction list's strip — the All tab first, then one per emoji in the
/// message's order (`CometChatReactionListViewModel.kt:247-268`).
public struct ReactionTab: Identifiable, Equatable, Sendable {

    /// The All tab's key — Android's `ALL_TAB_KEY` (`VM:43`). A cache key, **never shown**: the
    /// tab's label is ``ReactionListText/tabLabel(_:)``, which reads `cometchat_all`.
    public static let allKey = "All"

    /// ``allKey`` for the All tab, else the emoji. Android keys its request and user caches on
    /// exactly this string (`VM:71-72`).
    public let id: String
    /// The All tab's count is the sum of the others (`VM:256`).
    public let count: Int
    /// Whether the logged-in user reacted with this emoji. Always `false` on the All tab
    /// (`VM:260`); decides whether my removal deletes the tab (`VM:342-357`).
    public let reactedByMe: Bool

    /// `nil` for the All tab.
    public var emoji: String? { isAll ? nil : id }
    /// Whether this is the All tab.
    public var isAll: Bool { id == ReactionTab.allKey }

    public init(id: String, count: Int, reactedByMe: Bool) {
        self.id = id
        self.count = count
        self.reactedByMe = reactedByMe
    }
}

/// One row of the reaction list — a reaction and the person who made it (the SDK's
/// `Reaction`).
public struct ReactedUser: Identifiable, Equatable, Sendable {
    /// The reaction's id (`Reaction.id`).
    public let id: String
    /// Who reacted (`Reaction.uid`).
    public let uid: String
    /// `Reaction.reactedBy?.name`, else the uid.
    public let name: String
    /// `Reaction.reactedBy?.avatar`.
    public let avatarURL: URL?
    /// The emoji (`Reaction.reaction`).
    public let emoji: String
    /// When — whole seconds, as the SDK stores it. Carried, not drawn.
    public let reactedAt: Date
    /// Whether the reactor is the logged-in user — decided once, in the mapper, so both toolkits
    /// agree on which row says "You" and removes on tap (Compose `ReactedUserItem.kt:72`, Kotlin
    /// `ReactedUsersAdapter.kt:169`).
    public let isMe: Bool

    public init(id: String, uid: String, name: String, avatarURL: URL?, emoji: String,
                reactedAt: Date, isMe: Bool) {
        self.id = id
        self.uid = uid
        self.name = name
        self.avatarURL = avatarURL
        self.emoji = emoji
        self.reactedAt = reactedAt
        self.isMe = isMe
    }
}

/// What the reaction list's row area shows — Android's `ReactionListUIState`
/// (`chatuikit-core/…/state/ReactionListUIState.kt:9-32`).
///
/// ```
/// [initial] → loading      the first fetch, or any fetch with nothing displayed
/// loading   → content      a page arrived — even an empty one (RL9)
/// any       → error        a fetch failed; replaces the whole list
/// content   → empty        the last reaction was removed — never from a fetch
/// ```
///
/// No row count, no paging case and no connection case: an empty page is `content` with no rows,
/// neither reference shows a paging indicator, and the list registers no SDK listener.
public enum ReactionListUIState: Equatable, Sendable {
    /// Fetching with nothing to show. The toolkits draw the shimmer under the strip.
    case loading
    /// Rows are available — possibly none (RL9).
    case content
    /// The last reaction is gone; the host dismisses.
    case empty
    /// A fetch failed. The error text replaces the rows, even after a later page (RL24's sibling).
    case error(CometChatError)
}
