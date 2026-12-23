import Foundation

/// The sample apps' own words: the home's tabs and account menu, the user and group
/// details, the group sheets — what the apps show beside the Kit's components. In AppSupport's
/// catalogue (`Resources/Localizable.xcstrings`) in the Kit's 19 locales, so an app in Arabic shows
/// them in Arabic, as the Kit's own. Words the Kit also says take the Kit's translation.
///
/// A user or group name goes in between FSI and PDI, so a name in the other direction keeps its
/// place in the sentence; a count is formatted in the app's locale.
public enum AppStrings {

    // MARK: Shared with the screens before sign-in

    /// An alert's or sheet's button that goes back without acting.
    public static var cancel: String { AppSupportStrings.cancel }
    /// An alert's button that only closes it.
    public static var ok: String { AppSupportStrings.ok }

    // MARK: Home

    /// Home: the Chats tab's title, and the Chats list's.
    public static var chats: String { s("app_tab_chats", "Chats") }
    /// Home: the Calls tab's title.
    public static var calls: String { s("app_tab_calls", "Calls") }
    /// Home: the Users tab's title; New Chat: the Users segment.
    public static var users: String { s("app_tab_users", "Users") }
    /// Home: the Groups tab's title; New Chat: the Groups segment.
    public static var groups: String { s("app_tab_groups", "Groups") }
    /// Home (master and push sample apps): the Notifications tab's title.
    public static var notifications: String { s("app_tab_notifications", "Notifications") }
    /// Home: the account menu's entry that opens New Chat.
    public static var createConversation: String { s("app_menu_create_conversation", "Create conversation") }
    /// Home: the account menu's entry that opens Saved Messages.
    public static var savedMessages: String { s("app_menu_saved_messages", "Saved Messages") }
    /// Master app: the account menu's entry, and the agent list's title.
    public static var aiAssistants: String { s("app_ai_assistants", "AI Assistants") }
    /// Home: the account menu's entry that signs out.
    public static var logout: String { s("app_menu_logout", "Logout") }
    /// AI sample app: the home's title, the list of AI agents.
    public static var aiAgents: String { s("app_ai_agents", "AI Agents") }

    // MARK: Chat

    /// New Chat screen: its title.
    public static var newChat: String { s("app_new_chat", "New Chat") }
    /// Thread screen: the header's title.
    public static var thread: String { s("app_thread", "Thread") }
    /// Chat header's menu: opens search in the chat.
    public static var search: String { s("app_chat_search", "Search") }
    /// Chat header's menu: opens the user's or group's details.
    public static var viewDetails: String { s("app_chat_view_details", "View details") }

    // MARK: User details

    /// User details screen: its title.
    public static var userInfo: String { s("app_user_info", "User Info") }
    /// User details screen: the voice call tile.
    public static var voice: String { s("app_voice", "Voice") }
    /// User details screen: the video call tile.
    public static var video: String { s("app_video", "Video") }
    /// User and group details: the row that opens the pinned messages.
    public static var pinnedMessages: String { s("app_pinned_messages", "Pinned Messages") }
    /// User details: the row, and the confirmation's button, that blocks the user.
    public static var block: String { s("app_block", "Block") }
    /// User details: the row, and the confirmation's button, that unblocks the user; banned members: a member's unban button.
    public static var unblock: String { s("app_unblock", "Unblock") }
    /// User and group details: the row that deletes the chat; the confirmation's title in a group.
    public static var deleteChat: String { s("app_delete_chat", "Delete Chat") }
    /// User and group details: the confirmation's button that deletes.
    public static var delete: String { s("app_delete", "Delete") }
    /// User details: the line under the name once you blocked them. %@ is the user's name.
    public static func youBlocked(_ name: String) -> String { named(s("app_user_blocked_by_me", "You have blocked %@"), name) }
    /// User details: the line under the name when they blocked you. %@ is the user's name.
    public static func blockedYou(_ name: String) -> String { named(s("app_user_has_blocked_me", "%@ has blocked you"), name) }
    /// User details: the block confirmation's title.
    public static var blockTitle: String { s("app_block_confirm_title", "Block this contact?") }
    /// User details: the unblock confirmation's title.
    public static var unblockTitle: String { s("app_unblock_confirm_title", "Unblock this contact?") }
    /// User details: the delete confirmation's title.
    public static var deleteChatTitle: String { s("app_delete_chat_confirm_title", "Delete this chat?") }
    /// User details: the block confirmation's text.
    public static var blockMessage: String { s("app_block_confirm_message", "Are you sure you want to block this contact? You won't receive messages from them anymore.") }
    /// User details: the unblock confirmation's text.
    public static var unblockMessage: String { s("app_unblock_confirm_message", "Are you sure you want to unblock this contact?") }
    /// User and group details: the delete-chat confirmation's text.
    public static var deleteChatMessage: String { s("app_delete_chat_confirm_message", "Are you sure you want to delete this chat? This action cannot be undone.") }
    /// User details: the result once the user is blocked.
    public static var userBlocked: String { s("app_user_blocked", "User Blocked") }
    /// User details: the result when blocking failed.
    public static var blockFailed: String { s("app_block_failed", "Block Failed") }
    /// User details: the result once the user is unblocked.
    public static var userUnblocked: String { s("app_user_unblocked", "User Unblocked") }
    /// User details: the result when unblocking failed.
    public static var unblockFailed: String { s("app_unblock_failed", "Unblock Failed") }
    /// User details: the result when deleting the chat failed.
    public static var deleteFailed: String { s("app_delete_failed", "Delete Failed") }
    /// Chat: the bar in the composer's place once you blocked the user.
    public static var blockedBarMessage: String { s("app_blocked_bar_message", "You have blocked this user") }
    /// Chat: the blocked bar's button.
    public static var blockedBarUnblock: String { s("app_blocked_bar_unblock", "Unblock User") }

    // MARK: Groups

    /// Group sheets: the error when the server gave no message.
    public static var errorTryAgain: String { s("app_error_try_again", "Something went wrong. Please try again.") }
    /// Add Members: the error when the server gave no message.
    public static var errorGeneric: String { s("app_error_generic", "Something went wrong.") }
    /// Group rows and details: the member count. A plural.
    public static func membersCount(_ count: Int) -> String { counted(plural("app_group_members_count"), count) }
    /// New Group: the public type.
    public static var groupPublic: String { s("app_group_type_public", "Public") }
    /// New Group: the private type.
    public static var groupPrivate: String { s("app_group_type_private", "Private") }
    /// New Group: the password-protected type.
    public static var groupProtected: String { s("app_group_type_protected", "Protected") }
    /// New Group: the type picker's label.
    public static var groupType: String { s("app_group_type", "Type") }
    /// New Group: the name field's label.
    public static var groupName: String { s("app_group_name", "Name") }
    /// New Group: the name field's placeholder.
    public static var groupNamePlaceholder: String { s("app_group_name_placeholder", "Enter the group name") }
    /// New Group and Join Group: the password field's label.
    public static var password: String { s("app_group_password", "Password") }
    /// New Group and Join Group: the password field's placeholder.
    public static var passwordPlaceholder: String { s("app_group_password_placeholder", "Enter the Password") }
    /// New Group: the button that creates it.
    public static var createGroup: String { s("app_group_create", "Create Group") }
    /// Groups tab: the tag at the end of a group's row you have joined.
    public static var joined: String { s("app_group_joined", "joined") }
    /// Groups tab: the button, and the sheet's title, for a new group.
    public static var newGroup: String { s("app_group_new", "New Group") }
    /// Join Group sheet: its title.
    public static var joinGroupTitle: String { s("app_group_join_title", "Join Group") }
    /// Join Group sheet: the button that joins.
    public static var joinGroupButton: String { s("app_group_join_button", "Join group") }
    /// Group details: the leave confirmation's title.
    public static var leaveGroup: String { s("app_group_leave_title", "Leave Group") }
    /// Group details: the owner's row, and its confirmation's title, that deletes the group.
    public static var deleteAndExit: String { s("app_group_delete_and_exit", "Delete and Exit") }
    /// Group details: the leave confirmation's text.
    public static var leaveMessage: String { s("app_group_leave_confirm_message", "Are you sure you want to leave this group?") }
    /// Group details: the delete-and-exit confirmation's text.
    public static var deleteGroupMessage: String { s("app_group_delete_confirm_message", "Are you sure you want to delete this group? This action cannot be undone.") }
    /// Group details: the row, and the confirmation's button, that leaves the group.
    public static var leave: String { s("app_group_leave", "Leave") }
    /// Group chat: the bar in the composer's place once you left or were removed.
    public static var noLongerMember: String { s("app_group_no_longer_member", "You are no longer part of this group") }
    /// Group details: the tile that opens the members.
    public static var viewMembers: String { s("app_group_view_members", "View Members") }
    /// Group details: the tile; Add Members: the screen's title and its button.
    public static var addMembers: String { s("app_group_add_members", "Add Members") }
    /// Group details: the tile; Banned Members: the screen's title.
    public static var bannedMembers: String { s("app_group_banned_members", "Banned Members") }
    /// Group details: the screen's title.
    public static var groupDetails: String { s("app_group_details", "Group Details") }
    /// Add Members: the title while members are picked. %lld is how many.
    public static func selectedCount(_ count: Int) -> String { counted(s("app_selected_count", "%lld Selected"), count) }
    /// Banned Members: the empty state's title.
    public static var noBannedTitle: String { s("app_group_no_banned_title", "No Banned Members") }
    /// Banned Members: the empty state's text.
    public static var noBannedMessage: String { s("app_group_no_banned_message", "There are no banned members in this group") }
    /// Banned Members: the back button's spoken label.
    public static var back: String { s("app_back", "Back") }
    /// Banned Members: the unban confirmation's title. %@ is the member's name.
    public static func unbanTitle(_ name: String) -> String { named(s("app_unban_title", "Unban %@"), name) }
    /// Banned Members: the confirmation's button that unbans.
    public static var unban: String { s("app_unban", "Unban") }
    /// Banned Members: the unban confirmation's text. %@ is the member's name.
    public static func unbanMessage(_ name: String) -> String { named(s("app_unban_confirm_message", "Are you sure you want to unban %@?"), name) }

    // MARK: Master app's Groups tab

    /// Master app, Groups tab: the entry that opens a joined group's members.
    public static var myGroupMembers: String { s("app_demo_my_group_members", "My group's members") }
    /// Master app, Groups tab: the members list's title when the group has no name.
    public static var members: String { s("app_members", "Members") }
    /// Master app, Groups tab: the members list's menu entry that opens the group's chat.
    public static var chat: String { s("app_demo_chat", "Chat") }
    /// Master app, Groups tab: the members list's menu entry for single selection.
    public static var selectOne: String { s("app_demo_select_one", "Select one") }
    /// Master app, Groups tab: the members list's menu entry for multiple selection.
    public static var selectMany: String { s("app_demo_select_many", "Select many") }
    /// Master app, Groups tab: the members list's choice that turns selection off.
    public static var noSelection: String { s("app_demo_no_selection", "No selection") }
    /// Master app, Groups tab: the selection picker's label.
    public static var selection: String { s("app_demo_selection", "Selection") }
    /// Master app, Groups tab: the selection picker's single choice.
    public static var single: String { s("app_demo_single", "Single") }
    /// Master app, Groups tab: the selection picker's multiple choice.
    public static var multiple: String { s("app_demo_multiple", "Multiple") }

    // MARK: -

    private static func s(_ key: String, _ fallback: String) -> String {
        AppSupportStrings.s(key, fallback)
    }

    /// A catalogue plural: the bundle hands back the format with its plural rules attached, and
    /// ``counted(_:_:)`` picks the form for the count.
    private static func plural(_ key: String) -> String {
        AppSupportStrings.bundle.localizedString(forKey: key, value: nil, table: "Localizable")
    }

    static func named(_ format: String, _ name: String) -> String {
        String(format: format, "\u{2068}\(name)\u{2069}")
    }

    static func counted(_ format: String, _ count: Int) -> String {
        String.localizedStringWithFormat(format, count)
    }
}
