import Foundation

// The UIKit message list's strings — the Kotlin View toolkit's (`…kotlin…/CometChatMessageList.kt`
// at ff3d94b42), imported with `scripts/import-android-strings.py` (19 locales). `say_hello` and
// `be_first_to_send_message` exist only in `chatuikit-kotlin` (`--module chatuikit-kotlin`); the
// rest are in both toolkits. A file of its own so the list's parallel branches do not collide.

extension CometChatStrings {

    // MARK: Empty state (`CometChatMessageList.kt:1561-1582`)

    /// `cometchat_say_hello` — a 1:1 chat's empty title, "Say Hello to <name> 👋".
    public static func sayHello(_ name: String) -> String {
        String(format: s("cometchat_say_hello", "Say Hello to %@ 👋"), name)
    }
    /// `cometchat_be_first_to_send_message` — a group's empty subtitle.
    public static var beFirstToSendMessage: String {
        s("cometchat_be_first_to_send_message", "Be the first to send a message")
    }

    // MARK: Error state (`res/layout/cometchat_message_list.xml:120-133`)

    /// `cometchat_error_conversations_title`.
    public static var messageListErrorTitle: String { s("cometchat_error_conversations_title", "Oops!") }
    /// `cometchat_error_conversations_subtitle`.
    public static var messageListErrorSubtitle: String {
        s("cometchat_error_conversations_subtitle", "Looks like something went wrong.\nPlease try again.")
    }

    // MARK: Delete confirmation (`CometChatMessageList.kt:1377-1414`)

    /// `cometchat_delete_message_title`.
    public static var deleteMessageTitle: String { s("cometchat_delete_message_title", "Delete this Message?") }
    /// `cometchat_delete_message_subtitle`.
    public static var deleteMessageSubtitle: String {
        s("cometchat_delete_message_subtitle",
          "Are you sure you want to delete this message? This action cannot be undone.")
    }
}
