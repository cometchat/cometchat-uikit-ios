import Foundation

// The groups list's strings — Android's keys and translations at ff3d94b42, imported with
// `scripts/import-android-strings.py`. Ten of the twelve come from the Kotlin View toolkit
// (`--module chatuikit-kotlin`): where Android's two toolkits word a line differently, the
// View toolkit's wording is the one both iOS toolkits take (groups plan §2, rule 0). Two are
// Compose's, for controls only Compose labels.
//
// Cites: K — the View toolkit's `CometChatGroups.kt`; KI — its row; KL — its layout;
// C — Compose's `CometChatGroups.kt` (plans/ios-uikit-v6-groups/plan.md §1).

// MARK: - Title and state views

extension CometChatStrings {
    /// The screen's title — "Groups" (`cometchat_groups`, C:157).
    public static var groups: String { s("cometchat_groups", "Groups") }
    /// The empty state's title — "No Groups Found" (`cometchat_empty_groups_title`, KL:68).
    public static var emptyGroupsTitle: String { s("cometchat_empty_groups_title", "No Groups Found") }
    /// The empty state's subtitle (`cometchat_empty_groups_subtitle`, KL:76).
    public static var emptyGroupsSubtitle: String {
        s("cometchat_empty_groups_subtitle",
          "Create or join groups to see them listed here and start collaborating.")
    }
    /// The error state's title — "Oops!" (`cometchat_error_groups_title`, KL:103).
    public static var errorGroupsTitle: String { s("cometchat_error_groups_title", "Oops!") }
    /// The error state's subtitle — the View toolkit's sentence, not Compose's
    /// (`cometchat_error_groups_subtitle`, KL:111). GR20.
    public static var errorGroupsSubtitle: String {
        s("cometchat_error_groups_subtitle", "Looks like something went wrong. Please try again.")
    }
}

// MARK: - The row

extension CometChatStrings {
    /// A row's subtitle — "%d Members" for every count, one included
    /// (`cometchat_members_count`, the View toolkit's plain string, KI:260). GR12.
    public static func membersCount(_ count: Int) -> String {
        String(format: s("cometchat_members_count", "%d Members"), count)
    }
}

// MARK: - Selection toolbar and accessibility

extension CometChatStrings {
    /// The selection toolbar's close button — "Discard selection"
    /// (`cometchat_discard_selection`, C:404).
    public static var discardSelection: String { s("cometchat_discard_selection", "Discard selection") }
    /// The selection toolbar's submit button — "Submit selection of %1$d items"
    /// (`cometchat_submit_selection_description`, C:415–418).
    public static func submitSelectionDescription(_ count: Int) -> String {
        String(format: s("cometchat_submit_selection_description", "Submit selection of %1$d items"),
               count)
    }
    /// The list's own label — "Groups list with %1$d groups"
    /// (`cometchat_groups_list_description`, C:505–508).
    public static func groupsListDescription(_ count: Int) -> String {
        String(format: s("cometchat_groups_list_description", "Groups list with %1$d groups"), count)
    }
    /// Announced when the loading state appears — "Loading groups"
    /// (`cometchat_loading_groups`, K:487).
    public static var loadingGroups: String { s("cometchat_loading_groups", "Loading groups") }
    /// Announced when the empty state appears — "No groups" (`cometchat_no_groups`, K:513).
    public static var noGroups: String { s("cometchat_no_groups", "No groups") }
    /// Announced when the error state appears — "Error loading groups"
    /// (`cometchat_error_loading_groups`, K:528).
    public static var errorLoadingGroups: String {
        s("cometchat_error_loading_groups", "Error loading groups")
    }
}

// MARK: - iOS v5's words (scripts/import-v5-strings.py)

extension CometChatStrings {
    /// "Member" — the row's line for a group of one or none (v5 `MEMBER`).
    public static var v5Member: String { s("cometchat_v5_member", "Member") }
    /// "Members" (v5 `MEMBERS`).
    public static var v5Members: String { s("cometchat_v5_members", "Members") }
    /// The alert shown while a tapped public group is being joined (v5 `JOINING_GROUP`).
    public static var v5JoiningGroup: String { s("cometchat_v5_joining_group", "Joining Group") }
    /// Shown as a snackbar on the members list when the logged-in user is banned from the
    /// group (v5 `BANNED_FROM_GROUP`).
    public static var v5BannedFromGroup: String {
        s("cometchat_v5_banned_from_group", "You have been banned from this group.")
    }
}
