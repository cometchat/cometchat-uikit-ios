import Foundation

// The reaction list's strings (reactionlist/CometChatCore.md §7). Android's keys and English —
// imported with `scripts/import-android-strings.py` into all 19 locales; `cometchat_you` already
// shipped.

extension CometChatStrings {

    /// The All tab's label — "All" (`cometchat_all`). Android's Kotlin toolkit hardcodes the
    /// literal (RL12); the Kit's strings are its own.
    public static var reactionListAll: String { s("cometchat_all", "All") }

    /// My row's subtitle — "Tap to remove" (`cometchat_tap_to_remove`).
    public static var reactionListTapToRemove: String { s("cometchat_tap_to_remove", "Tap to remove") }

    /// The default error text — Android's two lines (`cometchat_reaction_list_error`).
    public static var reactionListError: String {
        s("cometchat_reaction_list_error", "Looks like something went wrong.\nPlease try again.")
    }

    /// "No reactions" (`cometchat_no_reactions`) — **imported, not rendered**: the Kotlin
    /// toolkit shows a blank list when the last reaction goes.
    public static var reactionListNoReactions: String { s("cometchat_no_reactions", "No reactions") }

    /// Each shimmer row's accessibility label (`cometchat_a11y_loading_reaction`).
    public static var reactionListA11yLoadingReaction: String {
        s("cometchat_a11y_loading_reaction", "Loading reaction")
    }

    /// The shimmer's accessibility label (`cometchat_a11y_loading_reactions_please_wait`).
    public static var reactionListA11yLoadingReactions: String {
        s("cometchat_a11y_loading_reactions_please_wait", "Loading reactions, please wait")
    }

    /// A tab's accessibility label — "❤️, 3 reactions" (`cometchat_a11y_reactions`).
    public static func reactionListA11yReactions(_ label: String, _ count: Int) -> String {
        String(format: s("cometchat_a11y_reactions", "%1$@, %2$@ reactions"), label, String(count))
    }

    /// My row's title — "You" (`cometchat_you`, the key the composer already reads).
    public static var reactionListYou: String { s("cometchat_you", "You") }
}
