import Foundation

// The group-action and call rows' accessibility labels — Android's keys and translations
// (chatuikit-compose `values*/strings.xml` at ff3d94b42). The rows' visible text is the mapper's
// `MessageText.action` (bubbles.md B9), not here.

extension CometChatStrings {
    /// A group-action row, read aloud — `cometchat_a11y_action_message`
    /// (Compose `CometChatActionBubble.kt:121`).
    public static func actionMessageAccessibility(_ text: String) -> String {
        String(format: s("cometchat_a11y_action_message", "Action message: %1$@"), text)
    }

    /// A call row, read aloud — `cometchat_a11y_call` (Compose `CometChatCallActionBubble.kt:115`).
    public static func callAccessibility(_ status: String) -> String {
        String(format: s("cometchat_a11y_call", "Call: %1$@"), status)
    }
}
