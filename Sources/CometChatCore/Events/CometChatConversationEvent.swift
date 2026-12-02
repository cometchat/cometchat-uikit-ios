import CometChatSDK

/// Conversation events raised by the Kit — Android's `CometChatConversationEvent`
/// (`core/events/CometChatConversationEvent.kt`).
public enum CometChatConversationEvent {
    case conversationDeleted(conversation: Conversation)
    case conversationUpdated(conversation: Conversation)
}
