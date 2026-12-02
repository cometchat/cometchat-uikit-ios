import Foundation

// The message list's strings — Android's keys and translations (chatuikit-compose
// `values*/strings.xml` at ff3d94b42). A file of its own so the list's parallel branches do not
// collide in `CometChatStrings.swift`.

extension CometChatStrings {
    /// The date separator for today's messages — `cometchat_today`. Compose's list uses it
    /// (`MessageListHelpers.kt:600`, `todayText`); "Yesterday" is the existing `yesterday`.
    public static var today: String { s("cometchat_today", "Today") }
}

extension CometChatStrings {
    /// The empty state's title — `cometchat_no_messages_yet` (Compose `MessageListHelpers.kt:170`).
    public static var noMessagesYet: String { s("cometchat_no_messages_yet", "No Messages Yet") }
    /// The empty state's subtitle with the chat's name — `cometchat_say_hi_to` (`:176`).
    public static func sayHiTo(_ name: String) -> String {
        String(format: s("cometchat_say_hi_to", "Say hi to %1$@ 👋"), name)
    }
    /// The empty state's subtitle without a name — `cometchat_start_conversation` (`:178`).
    public static var startConversation: String { s("cometchat_start_conversation", "Start a conversation") }
    /// The error state's subtitle — `cometchat_try_again_later` (`:305`); the title is
    /// ``somethingWentWrong``.
    public static var tryAgainLater: String { s("cometchat_try_again_later", "Please try again later.") }
    /// The loading shimmer's accessibility label — `cometchat_a11y_loading_messages` (`:120`).
    public static var loadingMessages: String { s("cometchat_a11y_loading_messages", "Loading messages") }
}

extension CometChatStrings {
    /// The unread separator's label — `cometchat_new` (Compose `MessageListHelpers.kt:487`).
    public static var newMessagesSeparator: String { s("cometchat_new", "New") }
}
