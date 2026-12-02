import Foundation

/// Every "what does this text say" decision of the reaction list — the one chokepoint both
/// toolkits ask, so neither composes a string (reactionlist/CometChatCore.md §4.2).
public enum ReactionListText {

    /// A tab's label: `"All 8"` or `"❤️ 3"` — the label, one space, the count (Kotlin
    /// `ReactionsHeaderAdapter.kt:73`; v5 `ReactionListCollectionCell.swift:57`). The All tab
    /// reads `cometchat_all`, never the key.
    public static func tabLabel(_ tab: ReactionTab) -> String {
        "\(label(tab)) \(tab.count)"
    }

    /// "You" on my row, else the reactor's name (`ReactedUsersAdapter.kt:169`).
    public static func title(for user: ReactedUser) -> String {
        user.isMe ? CometChatStrings.reactionListYou : user.name
    }

    /// "Tap to remove" on my row; `nil` on another's — no subtitle line at all
    /// (`ReactedUsersAdapter.kt:189`).
    public static func subtitle(for user: ReactedUser) -> String? {
        user.isMe ? CometChatStrings.reactionListTapToRemove : nil
    }

    /// The error text: the override, else Android's `cometchat_reaction_list_error`
    /// (`CometChatReactionList.kt:418`).
    public static func errorText(_ override: String?) -> String {
        override ?? CometChatStrings.reactionListError
    }

    /// A tab's accessibility label — Android's `cometchat_a11y_reactions` for every tab, the All
    /// tab included (Compose `ReactionHeaderTabs.kt:114`; its hardcoded All-tab suffix, RL18, is
    /// not copied).
    public static func tabAccessibilityLabel(_ tab: ReactionTab) -> String {
        CometChatStrings.reactionListA11yReactions(label(tab), tab.count)
    }

    /// A row's accessibility label: `"<title>, <emoji>"`, plus `", Tap to remove"` on mine.
    public static func rowAccessibilityLabel(_ user: ReactedUser) -> String {
        var parts = [title(for: user), user.emoji]
        if let subtitle = subtitle(for: user) { parts.append(subtitle) }
        return parts.joined(separator: ", ")
    }

    /// The shimmer's label (`cometchat_a11y_loading_reactions_please_wait`).
    public static var shimmerLabel: String { CometChatStrings.reactionListA11yLoadingReactions }

    /// Each shimmer row's label (`cometchat_a11y_loading_reaction`).
    public static var shimmerRowLabel: String { CometChatStrings.reactionListA11yLoadingReaction }

    private static func label(_ tab: ReactionTab) -> String {
        tab.isAll ? CometChatStrings.reactionListAll : tab.id
    }
}
