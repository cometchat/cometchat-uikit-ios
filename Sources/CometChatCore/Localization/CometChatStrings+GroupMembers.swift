import Foundation

// The group-members list's strings — Android's keys and translations at ff3d94b42, imported
// with `scripts/import-android-strings.py`. Eleven come from the Kotlin View toolkit
// (`--module chatuikit-kotlin`), whose wording wins where Compose's differs (rule 0); two are
// Compose's, for controls only Compose labels.
//
// **Not here on purpose:** the kick / ban confirmation sentence and the scope sheet's option
// names. Android writes both as English literals in its source, so v6 keeps them as English
// literals in `GroupMembersText` until they are ruled on (group-members ledger GM14, GM15).
//
// Cites: K — the View toolkit's `CometChatGroupMembers.kt`; KL — its layout; KLS — the scope
// sheet's layout; KA — its adapter; C / CU — Compose's component and its utils.

extension CometChatStrings {
    /// The screen's title — "Members" (`cometchat_group_members`, C:264).
    public static var groupMembers: String { s("cometchat_group_members", "Members") }
    /// The empty state's title — "No Members Available" (`cometchat_group_members_empty_title`, KL:48).
    public static var groupMembersEmptyTitle: String {
        s("cometchat_group_members_empty_title", "No Members Available")
    }
    /// The empty state's subtitle (`cometchat_group_member_empty_subtitle`, KL:56).
    public static var groupMembersEmptySubtitle: String {
        s("cometchat_group_member_empty_subtitle", "Add members to the group and see them listed here.")
    }
    /// The error state's title — a fixed sentence, never the SDK's message
    /// (`cometchat_error_loading_members`, KL:76). GM23.
    public static var errorLoadingMembers: String {
        s("cometchat_error_loading_members", "Unable to load members. Please try again.")
    }
    /// "Kick" (`cometchat_kick`, K:599).
    public static var kick: String { s("cometchat_kick", "Kick") }
    /// "Ban" (`cometchat_ban`, K:620).
    public static var ban: String { s("cometchat_ban", "Ban") }
    /// "Change Scope" — the option and the sheet's title (`cometchat_scope_change`, CU:110, KLS:48).
    public static var scopeChange: String { s("cometchat_scope_change", "Change Scope") }
    /// The scope sheet's subtitle (`cometchat_change_scope_subtitle`, KLS:57).
    public static var changeScopeSubtitle: String {
        s("cometchat_change_scope_subtitle",
          "You can change roles to manage group permissions and responsibilities.")
    }
    /// "Yes" — the confirmation's positive button (`cometchat_yes`, K:604).
    public static var yes: String { s("cometchat_yes", "Yes") }
    /// "No" — the confirmation's negative button (`cometchat_no`, K:605).
    public static var no: String { s("cometchat_no", "No") }
    /// "Owner" — the one scope chip that is localised (`cometchat_owner`, KA:612).
    public static var owner: String { s("cometchat_owner", "Owner") }
    /// The selection toolbar's submit button — "Submit selection of %1$@ members"
    /// (`cometchat_a11y_submit_selection_of_members`, C:599).
    public static func a11ySubmitSelectionOfMembers(_ count: Int) -> String {
        String(format: s("cometchat_a11y_submit_selection_of_members", "Submit selection of %1$@ members"),
               String(count))
    }
    /// The scope-change action's spoken name (`cometchat_a11y_change_scope`, C:852).
    public static var a11yChangeScope: String { s("cometchat_a11y_change_scope", "Change Scope") }
}

// iOS v5's words, where the members list follows v5 (scripts/import-v5-strings.py).
extension CometChatStrings {
    /// "Are you sure you want to ban" — the lead of the ban confirmation (v5 `BAN_MEMBER_ALERT`).
    public static var v5BanMemberAlert: String {
        s("cometchat_v5_ban_member_alert", "Are you sure you want to ban")
    }
    /// "Are you sure you want to kick" (v5 `KICK_MEMBER_ALERT`).
    public static var v5KickMemberAlert: String {
        s("cometchat_v5_kick_member_alert", "Are you sure you want to kick")
    }
    /// "from this group" (v5 `FROM_THIS_GROUP_TEXT`).
    public static var v5FromThisGroup: String { s("cometchat_v5_from_this_group", "from this group") }
    /// "Scope" — the change-scope swipe action's title (v5 `SCOPE`).
    public static var v5Scope: String { s("cometchat_v5_scope", "Scope") }
    /// "Done" — the selection bar's button (v5 `DONE`).
    public static var v5Done: String { s("cometchat_v5_done", "Done") }
}
