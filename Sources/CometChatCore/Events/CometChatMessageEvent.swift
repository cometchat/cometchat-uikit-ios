import CometChatSDK

/// Message events raised by the Kit — Android's `CometChatMessageEvent`
/// (`core/events/CometChatMessageEvent.kt`): the same 26 types, the same fields,
/// in the same order.
///
/// These describe what **this user** did through the Kit. The SDK does not echo a
/// user's own actions back, so the component that performed the action announces
/// it here and other components react.
///
/// Not `Sendable`: the payloads are SDK classes. The bus is `@MainActor`, so events
/// are created, delivered and read on the main actor.
public enum CometChatMessageEvent {
    /// A message was sent. Emitted `.inProgress` before the SDK call, then
    /// `.success` with the server's message or `.error` with the caller's.
    case messageSent(message: BaseMessage, status: MessageStatus)
    /// A message was edited. `.inProgress` means editing started.
    case messageEdited(message: BaseMessage, status: MessageStatus)
    case messageDeleted(message: BaseMessage)
    case messageRead(message: BaseMessage)
    case textMessageReceived(message: TextMessage)
    case mediaMessageReceived(message: MediaMessage)
    case customMessageReceived(message: CustomMessage)
    case typingStarted(indicator: TypingIndicator)
    case typingEnded(indicator: TypingIndicator)
    case messagesDelivered(receipt: MessageReceipt)
    case messagesRead(receipt: MessageReceipt)
    case reactionAdded(event: ReactionEvent)
    case reactionRemoved(event: ReactionEvent)
    case transientMessageReceived(message: TransientMessage)
    /// Android carries a drawable resource id. iOS has no resource ids, so the
    /// payload is the image's name.
    case liveReaction(icon: String)
    /// A reply was started (`.inProgress`) or sent (`.success`).
    case replyToMessage(message: BaseMessage, status: MessageStatus)
    case messageEditedByOther(message: BaseMessage)
    case messageDeletedByOther(message: BaseMessage)
    case messagesDeliveredToAll(receipt: MessageReceipt)
    case messagesReadByAll(receipt: MessageReceipt)
    case messageModerated(message: BaseMessage)
    case interactionGoalCompleted(receipt: InteractionReceipt)
    case messagePinned(message: BaseMessage)
    case messageUnpinned(message: BaseMessage)
    case messageSaved(message: BaseMessage)
    case messageUnsaved(message: BaseMessage)
}
