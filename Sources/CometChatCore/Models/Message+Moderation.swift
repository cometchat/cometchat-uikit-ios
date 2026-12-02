import Foundation

// The moderation notice's rule (plan §4 state 21) — in Core, so both toolkits draw the warning
// under the same messages.

extension ChatMessage {
    /// Whether the list's default bottom slot draws the moderation warning — Compose's
    /// `needsModeration` (`CometChatMessageBubble.kt:534-538`): a text or media message (the SDK's
    /// `TextMessage` / `MediaMessage`, category `message`) the moderator disapproved, unless
    /// `hideModerationView`. Pending and approved messages draw nothing.
    ///
    /// Deletion is not consulted, as Android (`InternalContentRenderer.kt:2080-2089`; Kotlin
    /// `InternalContentRenderer.kt:1133-1150`): a deleted message that was disapproved keeps the
    /// warning under its tombstone (android-bugs.md L110). v5 hid it (`CometChatMessageList.swift:1921`).
    public func showsModerationNotice(hideModerationView: Bool) -> Bool {
        !hideModerationView && kind.category == "message" && moderation == .disapproved
    }
}
