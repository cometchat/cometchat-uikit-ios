import Foundation

// The status line's strings — Android's keys and translations (chatuikit-compose
// `values*/strings.xml` at ff3d94b42), imported with `scripts/import-android-strings.py`.
// A file of its own so the list's parallel branches do not collide.

extension CometChatStrings {
    /// The pinned indicator's accessibility label — `cometchat_pinned`
    /// (Compose `InternalContentRenderer.kt:1883`; v5's `PINNED_INDICATOR`).
    public static var pinnedIndicator: String { s("cometchat_pinned", "Pinned") }
    /// The saved indicator's accessibility label — `cometchat_saved` (`:1893`; v5's `SAVED_INDICATOR`).
    public static var savedIndicator: String { s("cometchat_saved", "Saved") }

    /// A receipt's accessibility label — Compose's `CometChatReceipts` content descriptions
    /// (`receipts/CometChatReceipts.kt:51-56`): `cometchat_a11y_message_in_progress`, `…_sent`,
    /// `…_delivered`, `…_read`, `…_error`.
    public static func receiptAccessibilityLabel(_ state: ReceiptState) -> String {
        switch state {
        case .sending: s("cometchat_a11y_message_in_progress", "Message in progress")
        case .sent: s("cometchat_a11y_message_sent", "Message sent")
        case .delivered: s("cometchat_a11y_message_delivered", "Message delivered")
        case .read: s("cometchat_a11y_message_read", "Message read")
        case .failed: s("cometchat_a11y_message_error", "Message error")
        }
    }
}
