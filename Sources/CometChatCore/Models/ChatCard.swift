import Foundation

// The card message's reading (bubbles.md §4.13). A card is a `card/card` message — the SDK's
// `CardMessage` — whose `data.card` holds a Card Schema the cards renderer draws. Behaviour is
// Compose's `CometChatCardBubble` (`CometChatCardBubble.kt:56-83`) and, identically, Kotlin's
// `setMessage` (`cardbubble/CometChatCardBubble.kt:67-89`). Pure values: the bubble reads what
// this decides, so the two toolkits read one decision (B9).
//
// How the mapper carries it: `ChatMessage.custom` = `CustomPayload(customType: "card",
// data: ["card": <getCard()>])` — the key present only when the SDK's `getCard()` is non-nil — and
// `ChatMessage.text` = `getText()`. The SDK's `getFallbackText()` is not carried: it reads
// `card.fallbackText` (Android SDK `CardMessage.java:69-73`; iOS SDK `CardMessage.swift:53-55`),
// so it is derived here from the card itself.

/// How both Android toolkits read a card message.
public enum ChatCard {
    /// The key the card's schema is carried under — the SDK's `data.card`.
    public static let cardKey = "card"
    /// The key inside the card the SDK's `getFallbackText()` reads (`KEY_AGENTIC_CARD_FALLBACK_TEXT`).
    public static let fallbackTextKey = "fallbackText"

    /// The schema handed to the renderer — `message.card?.toString() ?: ""` (`CometChatCardBubble.kt:56-57`;
    /// Kotlin `:67-68`): the card as JSON, `""` when there is none. A present card is never `""` — even
    /// `{}` serialises to `"{}"` — so the renderer, not the Kit's fallback, answers for a card it cannot
    /// parse (android-bugs.md L175).
    public static func schemaJSON(_ payload: CustomPayload?) -> String {
        payload?.optString(cardKey) ?? ""
    }

    /// Whether the bubble draws the card; otherwise it draws ``fallbackText(_:)`` — Compose's
    /// `cardJson.isEmpty()` (`:68`).
    public static func rendersCard(_ message: ChatMessage) -> Bool {
        !schemaJSON(message.custom).isEmpty
    }

    /// The SDK's `getFallbackText()`: the card's `fallbackText` as org.json's `optString(key, null)`
    /// reads it, `nil` with no card or no key (Android SDK `CardMessage.java:69-73`).
    public static func cardFallbackText(_ payload: CustomPayload?) -> String? {
        guard case .object(let fields)? = payload?.data[cardKey] else { return nil }
        return CustomPayload(customType: "", data: fields).optString(fallbackTextKey)
    }

    /// The text drawn when there is no card — `fallbackText?.ifEmpty { null } ?: text?.ifEmpty { null }
    /// ?: stringResource(cometchat_message_card)` (`CometChatCardBubble.kt:70-72`; Kotlin `:72-74`).
    ///
    /// The first choice lives inside the card, and the fallback is drawn only when there is no card, so
    /// it never applies: the fallback is the message's text, else "Card Message" (android-bugs.md L175).
    /// Kept, as Android keeps it, for a mapper that fills the card some other way.
    public static func fallbackText(_ message: ChatMessage) -> String {
        if let fallback = cardFallbackText(message.custom), !fallback.isEmpty { return fallback }
        if let text = message.text, !text.isEmpty { return text }
        return CometChatStrings.cardMessage
    }
}
