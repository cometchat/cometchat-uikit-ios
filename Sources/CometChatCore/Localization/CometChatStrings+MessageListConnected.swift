import Foundation

// The connected list's strings (plan §7 `message-list/connected`) — Android's keys and translations
// (chatuikit-compose `values*/strings.xml` at ff3d94b42), imported with
// `scripts/import-android-strings.py`. The delete confirmation's buttons reuse `optionDelete`
// (`cometchat_delete`) and `cancel`, as Compose does (`CometChatMessageList.kt:2183-2187`).

extension CometChatStrings {

    // MARK: Delete confirmation (`CometChatMessageList.kt:2180-2204`)

    /// `cometchat_delete_message_title`.
    public static var deleteMessageConfirmTitle: String {
        s("cometchat_delete_message_title", "Delete this Message?")
    }
    /// `cometchat_delete_message_subtitle`.
    public static var deleteMessageConfirmBody: String {
        s("cometchat_delete_message_subtitle",
          "Are you sure you want to delete this message? This action cannot be undone.")
    }
}
