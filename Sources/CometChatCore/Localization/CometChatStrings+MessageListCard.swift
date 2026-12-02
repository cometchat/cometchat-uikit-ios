import Foundation

// The card bubble's string (bubbles.md §4.13) — Android's key and translations (chatuikit-compose
// `values*/strings.xml` at ff3d94b42), already in the catalog for the composer's reply preview.

extension CometChatStrings {
    /// The card bubble's last fallback when the message has no card and no text — `cometchat_message_card`,
    /// "Card Message" (`CometChatCardBubble.kt:72`; Kotlin `cardbubble/CometChatCardBubble.kt:74`).
    public static var cardMessage: String { s("cometchat_message_card", "Card Message") }
}
