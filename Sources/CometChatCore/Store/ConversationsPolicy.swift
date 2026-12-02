import Foundation
import CometChatSDK

/// The behaviour hooks Android exposes as `open fun` overrides on its ViewModel —
/// expressed as a **value**, not a subclass (plan §14.7 D1).
///
/// Android:
///
/// ```kotlin
/// class MyVM : CometChatConversationsViewModel() {
///     override fun willUpdateIncrementUnreadCount(message: BaseMessage) = …
/// }
/// ```
///
/// iOS:
///
/// ```swift
/// CometChatConversations(policy: .init(
///     shouldIncrementUnreadCount: { message in message.category != .action }
/// ))
/// ```
///
/// Why a value rather than an `open class`: Swift developers inject and compose
/// rather than subclass, subclassing an `@Observable` is fragile, and a struct of
/// closures is testable with no class hierarchy at all. The store stays
/// non-`final` regardless, so subclassing remains available as an escape hatch
/// for anything these hooks do not cover.
///
/// Every hook is defaulted — `.init()` is the shipping behaviour, so overriding
/// one costs one line and never requires restating the others.
public struct ConversationsPolicy: Sendable {

    /// Should this message bump the conversation's unread count?
    ///
    /// Android: `willUpdateIncrementUnreadCount` (VM:423–436). It answers for **custom
    /// messages only**: `metaData["incrementUnreadCount"]` when the sender set it, else the
    /// message's own `updateConversation` flag; anything else is `false`. The store reads it
    /// as half of the custom-message gate, exactly as Android does — the unread count itself
    /// is computed from the message id and `readAt` (android-bugs C12), not from this hook.
    ///
    /// The shipped default used to be `{ _ in true }` and had no readers at all, so a custom
    /// message that opted out of conversation updates still moved its row (G21).
    public var shouldIncrementUnreadCount: @Sendable (BaseMessage) -> Bool

    /// Should this custom message update the conversation at all?
    ///
    /// Android: `shouldUpdateConversationForCustomMessage` (VM:445–448), which is
    /// ``shouldIncrementUnreadCount`` **or** the SDK's `customMessages` conversation-update
    /// setting. The store applies both of those; this closure is the third chance to say yes,
    /// for an app whose custom type opts out of updates and out of the setting but must still
    /// surface. The single most customised hook — apps define their own custom types and
    /// often have ones that must stay invisible in the list (silent presence pings,
    /// telemetry), which is what the two gates above are for.
    ///
    /// Default: `false` — no extra yes. It used to be `{ _ in true }`, which made the hook
    /// unconditional and the other two unreachable.
    public var shouldUpdateForCustomMessage: @Sendable (CustomMessage) -> Bool

    /// Is this a threaded reply?
    ///
    /// Android: `isThreadedMessage`. Threaded replies conventionally do NOT bump
    /// the parent conversation. Default: `parentMessageId > 0`.
    public var isThreadedMessage: @Sendable (BaseMessage) -> Bool

    public init(
        shouldIncrementUnreadCount: @escaping @Sendable (BaseMessage) -> Bool
            = ConversationsPolicy.willUpdateIncrementUnreadCount,
        shouldUpdateForCustomMessage: @escaping @Sendable (CustomMessage) -> Bool = { _ in false },
        isThreadedMessage: @escaping @Sendable (BaseMessage) -> Bool = { $0.parentMessageId > 0 }
    ) {
        self.shouldIncrementUnreadCount = shouldIncrementUnreadCount
        self.shouldUpdateForCustomMessage = shouldUpdateForCustomMessage
        self.isThreadedMessage = isThreadedMessage
    }

    /// Android `willUpdateIncrementUnreadCount` (VM:423–436), verbatim: a custom message's
    /// `metaData["incrementUnreadCount"]` if present — `false` when it is not a boolean, as
    /// Android's `catch` returns — otherwise the message's `updateConversation` flag; and
    /// `false` for every other kind of message.
    public static let willUpdateIncrementUnreadCount: @Sendable (BaseMessage) -> Bool = { message in
        guard let custom = message as? CustomMessage else { return false }
        if let flag = custom.metaData?["incrementUnreadCount"] {
            return flag as? Bool ?? false
        }
        return custom.updateConversation
    }

    /// Shipping behaviour.
    public static let `default` = ConversationsPolicy()
}
