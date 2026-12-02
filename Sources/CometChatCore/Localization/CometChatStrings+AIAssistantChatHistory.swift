import Foundation

// The AI assistant chat history's strings (aiassistantchathistory/plan.md §6.5). Five keys are new,
// imported from `chatuikit-kotlin` at `fd4ae7b16` into all 19 locales with Android's English. The
// rest of the screen's copy reuses existing keys — `optionDelete`, `cancel`, `a11yClose`, `today`,
// `yesterday`, `errorConversationsTitle` ("Oops!"), `messageListErrorSubtitle`,
// `deleteConversationTitle` / `…Message` and `deleteConversationError` — the View toolkit's words
// wherever the two Android toolkits disagree (H15–H17, rule 0).

extension CometChatStrings {

    /// The screen's title — "Chat History" (`cometchat_chat_history`, K `strings.xml:305`).
    public static var chatHistoryTitle: String { s("cometchat_chat_history", "Chat History") }

    /// The row above the list — "New Chat" (`cometchat_new_chat`, K `:304`).
    public static var newChatTitle: String { s("cometchat_new_chat", "New Chat") }

    /// The empty state's title (`cometchat_no_conversations_history_title`, K `:302`).
    public static var noConversationHistoryTitle: String {
        s("cometchat_no_conversations_history_title", "No conversation history found")
    }

    /// The empty state's subtitle (`cometchat_no_conversations_history_subtitle`, K `:303`).
    public static var noConversationHistorySubtitle: String {
        s("cometchat_no_conversations_history_subtitle", "Start a chat by tapping the 'New Chat' button")
    }

    /// The date header of a message with no `sentAt` — "Updating" (`cometchat_updating`, K `:78`;
    /// KA `:171-177`, H13). Compose hard-codes the English; the View toolkit's key wins.
    public static var updating: String { s("cometchat_updating", "Updating") }
}
