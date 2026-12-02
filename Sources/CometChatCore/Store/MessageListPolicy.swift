import Foundation

/// The message list's behaviour hooks, as a value (plan D5; CometChatCore.md §6) — the same
/// contract as `ConversationsPolicy`: every hook defaulted, `.init()` is the shipping behaviour.
///
/// Started by `message-list/menu` with the swipe rule; `message-list/store` adds the store's hooks
/// (sound, which live messages show, threaded, unread) beside it. Each default is the rule
/// Android's view model hard-codes, so overriding one hook costs one line and restates nothing.
public struct MessageListPolicy: Sendable {

    /// Whether a row can be swiped to reply — Android's `isSwipeToReplyEligible`
    /// (Compose `SwipeToReplyModifier.kt:68-84`). The list's `swipeToReplyEnabled` and the agent
    /// chat switch sit above it (`CometChatMessageList.kt:804-805`).
    public var swipeToReplyEligible: @Sendable (ChatMessage) -> Bool

    /// Whether an incoming message the list adds plays the incoming sound. The store has already
    /// decided it is another user's message at the latest position, and `disableSoundForMessages`
    /// still wins (VM `:3631-3637`, `:4880-4882`). Default: every such message.
    public var shouldPlaySound: @Sendable (ChatMessage) -> Bool

    /// Whether a live message that passed the request's type and category filter is shown — the
    /// custom-type hiding hook (VM `matchesConfiguredFilter`, `:4800-4802`, runs first). Default:
    /// every message.
    public var shouldShowInList: @Sendable (ChatMessage) -> Bool

    /// Whether a live message is a thread reply, which the main list counts on its parent instead of
    /// showing — Android's `message.parentMessageId > 0` (VM `:4853`, `:4040`).
    public var isThreadedMessage: @Sendable (ChatMessage) -> Bool

    /// Whether a message after the last read one counts as unread for the "New" separator —
    /// Android's `getFirstUnreadMessage`: not the logged-in user's, not deleted (VM `:3659-3672`).
    /// The second argument is the logged-in user's uid.
    public var countsAsUnread: @Sendable (ChatMessage, String?) -> Bool

    public init(swipeToReplyEligible: @escaping @Sendable (ChatMessage) -> Bool = MessageListPolicy.isSwipeToReplyEligible,
                shouldPlaySound: @escaping @Sendable (ChatMessage) -> Bool = { _ in true },
                shouldShowInList: @escaping @Sendable (ChatMessage) -> Bool = { _ in true },
                isThreadedMessage: @escaping @Sendable (ChatMessage) -> Bool = MessageListPolicy.isThreadReply,
                countsAsUnread: @escaping @Sendable (ChatMessage, String?) -> Bool = MessageListPolicy.isUnreadCandidate) {
        self.swipeToReplyEligible = swipeToReplyEligible
        self.shouldPlaySound = shouldPlaySound
        self.shouldShowInList = shouldShowInList
        self.isThreadedMessage = isThreadedMessage
        self.countsAsUnread = countsAsUnread
    }

    /// Shipping behaviour.
    public static let `default` = MessageListPolicy()

    /// Android's rule, exactly: no swipe on an `action`, `call`, `agentic` or `stream` message, a
    /// deleted one, or one not yet sent (`sentAt` or `id` of 0). A moderated message — pending or
    /// disapproved — **is** swipeable, and so is a failed one once it has an id: Android checks
    /// neither, which v5 did (android-bugs.md).
    public static func isSwipeToReplyEligible(_ message: ChatMessage) -> Bool {
        let category = message.kind.category.lowercased()
        if ["action", "call", "agentic", "stream"].contains(category) { return false }
        return !message.isDeleted && message.sentAt.timeIntervalSince1970 != 0 && message.id != 0
    }

    /// Android's thread-reply test: a parent id above zero (VM `:4853`).
    public static func isThreadReply(_ message: ChatMessage) -> Bool {
        (message.parentMessageID ?? 0) > 0
    }

    /// Android's unread test (VM `:3664-3671`), after the id comparison: not sent by the logged-in
    /// user, not deleted.
    public static func isUnreadCandidate(_ message: ChatMessage, currentUserUID: String?) -> Bool {
        message.sender.id != currentUserUID && !message.isDeleted
    }
}
