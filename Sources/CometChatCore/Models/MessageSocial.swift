import Foundation

// The rules behind a row's reply, reactions and thread regions (plan §4 states 18, 19, 20, 45).
// They are decisions about what a message shows, not how it looks, so they live here and both
// toolkits read one answer (FINDINGS §26) — the UIKit toolkit's Kotlin source applies the same
// four-chip limit and highlight (`CometChatMessageReaction.kt:65-124`).

/// How a reactions footer lays out a message's reactions: at most ``limit`` chips, in the
/// SDK's order, then one "+N" chip for the rest (Compose `InternalContentRenderer.kt:316`,
/// `:2219`, `:2261-2292`; Kotlin `CometChatMessageReaction.kt:65-92`, `REACTION_LIMIT`
/// `InternalContentRenderer.kt:1293`).
package struct ReactionChipLayout: Equatable, Sendable {
    /// Android's `REACTION_LIMIT`, both toolkits.
    public static let limit = 4

    /// The reactions drawn as their own chips — the first ``limit``.
    public let chips: [ChatReaction]
    /// How many distinct reactions the "+N" chip stands for; `0` when there is no such chip.
    /// It counts reactions, not the people behind them — `reactions.size - REACTION_LIMIT`.
    public let overflowCount: Int
    /// Whether the "+N" chip is highlighted like a chip I reacted with: any hidden reaction is
    /// mine (`reactions.drop(REACTION_LIMIT).any { it.reactedByMe }`).
    public let overflowReactedByMe: Bool

    public init(_ reactions: [ChatReaction], limit: Int = ReactionChipLayout.limit) {
        let limit = max(0, limit)
        chips = Array(reactions.prefix(limit))
        let hidden = reactions.dropFirst(limit)
        overflowCount = hidden.count
        overflowReactedByMe = hidden.contains { $0.reactedByMe }
    }

    /// Whether the "+N" chip is drawn.
    public var hasOverflow: Bool { overflowCount > 0 }
}

extension ChatMessage {
    /// Whether the default thread region shows "N replies": a reply count above zero on a
    /// message that is not deleted (Compose `DefaultThreadView`, `InternalContentRenderer.kt:1974`;
    /// v5 the same, `CometChatMessageList.swift:1521`).
    public var showsThreadIndicator: Bool { replyCount > 0 && !isDeleted }

    /// Whether the default reply region shows the quoted message: a quote on a message that is
    /// not deleted (Compose `DefaultReplyView`, `InternalContentRenderer.kt:2031-2032`).
    public var showsQuote: Bool { quoted != nil && !isDeleted }

    /// Whether the default reactions footer is drawn: any reaction, on any message — a deleted
    /// one included (`CometChatMessageBubble.kt:605`; android-bugs.md L16).
    public var showsReactions: Bool { !reactions.isEmpty }

    /// Whether the quote takes the outgoing (white) colours. Android decides it from the
    /// sender — `getLoggedInUser()?.uid == message.sender?.uid` — not from the bubble's side
    /// (`InternalContentRenderer.kt:2035-2045`; Kotlin `:1060-1073`), so a left-aligned list
    /// draws its own messages' quotes white on the incoming bubble (android-bugs.md L106).
    public func quoteIsOwn(currentUserUID: String?) -> Bool {
        currentUserUID == sender.id
    }
}
