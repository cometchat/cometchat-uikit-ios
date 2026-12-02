import Foundation

// The message list's AI surfaces (plan §2.3, §4 states 32–34 and 38) — Android's keys and
// translations (chatuikit-compose `values*/strings.xml` at ff3d94b42), imported with
// `scripts/import-android-strings.py`.

extension CometChatStrings {
    /// The smart-replies panel's title, "Smart Replies" — `cometchat_smart_replies`
    /// (`CometChatAISmartRepliesView.kt:133`).
    public static var smartReplies: String { s("cometchat_smart_replies", "Smart Replies") }
    /// The summary panel's title, "Conversation Summary" — `cometchat_conversation_summary`
    /// (`CometChatAIConversationSummaryView.kt:101`).
    public static var conversationSummary: String { s("cometchat_conversation_summary", "Conversation Summary") }
    /// The starter panel's accessibility label — `cometchat_a11y_ai_conversation_starters`
    /// (`CometChatAIConversationStarterView.kt:84`).
    public static var a11yAIConversationStarters: String {
        s("cometchat_a11y_ai_conversation_starters", "AI Conversation Starters")
    }
    /// The summary panel's accessibility label — `cometchat_a11y_ai_conversation_summary`
    /// (`CometChatAIConversationSummaryView.kt:93`).
    public static var a11yAIConversationSummary: String {
        s("cometchat_a11y_ai_conversation_summary", "AI Conversation Summary")
    }
    /// The smart-replies panel's accessibility label — `cometchat_a11y_ai_smart_replies`
    /// (`CometChatAISmartRepliesView.kt:98`).
    public static var a11yAISmartReplies: String { s("cometchat_a11y_ai_smart_replies", "AI Smart Replies") }
    /// The summary's close button — `cometchat_a11y_close_conversation_summary`
    /// (`CometChatAIConversationSummaryView.kt:193`).
    public static var a11yCloseConversationSummary: String {
        s("cometchat_a11y_close_conversation_summary", "Close conversation summary")
    }
    /// The smart replies' close button — `cometchat_a11y_close_smart_replies`
    /// (`CometChatAISmartRepliesView.kt:193`).
    public static var a11yCloseSmartReplies: String {
        s("cometchat_a11y_close_smart_replies", "Close smart replies")
    }
    /// One starter, "Conversation starter: <text>" — `cometchat_a11y_conversation_starter`
    /// (`CometChatAIConversationStarterView.kt:205`).
    public static func a11yConversationStarter(_ starter: String) -> String {
        String(format: s("cometchat_a11y_conversation_starter", "Conversation starter: %1$@"), starter)
    }
    /// One reply, "Smart reply: <text>" — `cometchat_a11y_smart_reply` (`CometChatAISmartRepliesView.kt:268`).
    public static func a11ySmartReply(_ reply: String) -> String {
        String(format: s("cometchat_a11y_smart_reply", "Smart reply: %1$@"), reply)
    }
    /// The summary text, "Summary: <text>" — `cometchat_a11y_summary` (`CometChatAIConversationSummaryView.kt:254`).
    public static func a11ySummary(_ summary: String) -> String {
        String(format: s("cometchat_a11y_summary", "Summary: %1$@"), summary)
    }
    /// Two lines read as one, "<title>. <subtitle>" — `cometchat_a11y_text`, the empty state's
    /// label (`MessageListHelpers.kt:185`).
    public static func a11yText(_ title: String, _ subtitle: String) -> String {
        String(format: s("cometchat_a11y_text", "%1$@. %2$@"), title, subtitle)
    }
}
