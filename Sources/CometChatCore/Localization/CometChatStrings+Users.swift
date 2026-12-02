import Foundation

// The users list's words — Android's keys and English (plans/ios-uikit-v6-users-parity).

extension CometChatStrings {
    /// The empty state's title — "No Users Available" (`cometchat_user_list_empty_state_title`,
    /// Compose C:285). Kotlin's "No Users Found" with no subtitle was overruled (plan D10).
    public static var emptyUsersTitle: String {
        s("cometchat_user_list_empty_state_title", "No Users Available")
    }
    /// The empty state's subtitle (`cometchat_user_list_empty_state_subtitle`, C:286).
    public static var emptyUsersSubtitle: String {
        s("cometchat_user_list_empty_state_subtitle",
          "Add contacts to start conversations and see them listed here.")
    }
    /// The error state's title — "Oops!". Android reuses the conversations key for it
    /// (`cometchat_error_conversations_title`, KL:90; ledger US29).
    public static var errorUsersTitle: String { s("cometchat_error_conversations_title", "Oops!") }
    /// The error state's subtitle (`cometchat_something_went_wrong_please_try_again`, KL:98).
    public static var errorUsersSubtitle: String {
        s("cometchat_something_went_wrong_please_try_again", "Something went wrong. Please try again.")
    }
    /// A row's checkbox, read by VoiceOver — "Select user" (`cometchat_select_user`, KLI:36).
    public static var selectUser: String { s("cometchat_select_user", "Select user") }
    /// The selection bar's submit button — "Submit selection" (`cometchat_submit_selection`,
    /// the Kotlin toolbar's, XTB:203).
    public static var submitSelection: String { s("cometchat_submit_selection", "Submit selection") }
}
