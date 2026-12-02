import Foundation

// The deleted-message tombstone's strings and the unsupported fallback's text (plan §4 states
// 15, 25; bubbles.md §4.6, B8) — Android's keys and translations (chatuikit-compose
// `values*/strings.xml` at ff3d94b42).

extension CometChatStrings {
    /// The tombstone's copy when the mapper supplies none — `cometchat_this_message_deleted`,
    /// Compose's `CometChatDeleteBubble` default (`CometChatDeleteBubble.kt:60`).
    public static var tombstone: String { s("cometchat_this_message_deleted", "This message was deleted") }
    /// The tombstone's accessibility description — `cometchat_a11y_deleted_message`
    /// (`CometChatDeleteBubble.kt:96-102`).
    public static var deletedMessage: String { s("cometchat_a11y_deleted_message", "Deleted message") }
    /// The tombstone glyph's accessibility label — `cometchat_a11y_delete_icon`
    /// (`CometChatDeleteBubble.kt:107`).
    public static var deleteIcon: String { s("cometchat_a11y_delete_icon", "Delete icon") }

    /// The unsupported fallback's text, "Unsupported: category_type" — Compose's `FallbackBubble`
    /// (`CometChatMessageBubble.kt:803-810`), hardcoded English in every locale, not a key
    /// (android-bugs.md L76). Here, not in the view, so the bubble holds no string (B9).
    public static func unsupportedMessage(_ kind: MessageKind) -> String {
        "Unsupported: \(kind.category)_\(kind.type)"
    }
}
