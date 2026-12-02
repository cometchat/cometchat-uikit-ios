import Foundation

// Saved Messages' strings (savedmessages/CometChatCore.md §7). Android's keys and Android's
// English (batch X7), imported from `chatuikit-kotlin` at `fd4ae7b16` into all 19 locales. The
// rest of the screen's copy reuses existing keys: `optionUnsave` ("Unsave", SV16),
// `unsaveMessageConfirmTitle` / `…Body`, `messageUnsaved`, `cancel`, `CometChatCoreStrings.youTitle`,
// `errorConversationsTitle` ("Oops!") and `somethingWentWrongPleaseTryAgain`.

extension CometChatStrings {

    /// The screen's title — "Saved Messages" (`cometchat_saved_messages`, K `strings.xml:225`).
    /// Never carries the count (SM-D15, SV6).
    public static var savedMessages: String { s("cometchat_saved_messages", "Saved Messages") }

    /// The empty state's title — "No saved messages yet" (`cometchat_no_saved_messages`, K `:228`).
    public static var noSavedMessages: String { s("cometchat_no_saved_messages", "No saved messages yet") }

    /// The empty state's subtitle (`cometchat_no_saved_messages_subtitle`, K `:229`).
    public static var noSavedMessagesSubtitle: String {
        s("cometchat_no_saved_messages_subtitle", "Save messages to keep them handy whenever you need them.")
    }

    /// The row glyph's accessibility description — "Message type icon"
    /// (`cometchat_message_type_icon`, K `:368`).
    public static var messageTypeIcon: String { s("cometchat_message_type_icon", "Message type icon") }
}
