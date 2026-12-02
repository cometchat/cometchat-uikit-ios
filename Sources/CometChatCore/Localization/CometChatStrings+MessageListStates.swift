import Foundation

// The moderation notice's strings (plan §4 state 21) — Android's keys and translations
// (chatuikit-compose `values*/strings.xml` at ff3d94b42).

extension CometChatStrings {
    /// The warning under a disapproved message when the mapper supplies none —
    /// `cometchat_moderation_block_message`, Compose's `DefaultBottomView` (`InternalContentRenderer.kt:2113`).
    public static var moderationBlockMessage: String {
        s("cometchat_moderation_block_message", "Your message was blocked due to moderation policies")
    }
    /// The warning glyph's accessibility label — `cometchat_a11y_moderation_warning`
    /// (`InternalContentRenderer.kt:2107`).
    public static var moderationWarning: String { s("cometchat_a11y_moderation_warning", "Moderation warning") }
}
