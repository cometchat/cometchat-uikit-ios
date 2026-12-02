/// Thread events raised by the Kit — Android's `CometChatThreadEvent`
/// (`core/events/CometChatThreadEvent.kt`).
///
/// Its only emitter is ``CometChatThreadSubscription``.
public enum CometChatThreadEvent: Sendable {
    /// This user's subscription to the thread rooted at `parentMessageId` changed —
    /// or, on a failed toggle, changed back.
    case subscriptionChanged(parentMessageId: Int, subscribed: Bool)
}
