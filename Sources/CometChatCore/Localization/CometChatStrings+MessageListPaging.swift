import Foundation

// The message list's new-message indicator (state 23). Compose's `DefaultNewMessageIndicator`
// hardcodes its accessibility text in English (`MessageListHelpers.kt:366-371`) although the
// keys `cometchat_new_message_count_singular` / `_plural` exist in its strings — so the SwiftUI
// toolkit says it in English in every locale (android-bugs.md L87). Not keys: nothing to import.

extension CometChatStrings {
    /// The indicator's accessibility label: "999+ new messages. …" from 1000, "1 new message. …",
    /// "N new messages. …", or just "Tap to scroll to bottom" with no count — Compose's English
    /// in every locale (L87).
    public static func newMessageIndicatorAccessibilityLabel(count: Int) -> String {
        switch count {
        case 1000...: "999+ new messages. Tap to scroll to bottom"
        case 1: "1 new message. Tap to scroll to bottom"
        case 1...: "\(count) new messages. Tap to scroll to bottom"
        default: "Tap to scroll to bottom"
        }
    }

    /// The indicator's badge: the count, "999+" from 1000 — Compose's `CometChatBadgeCount`
    /// (`CometChatBadgeCount.kt:78-82`) and v5's `CometChatNewMessageIndicator.set(count:)` agree.
    public static func newMessageIndicatorBadge(count: Int) -> String {
        count >= 1000 ? "999+" : "\(count)"
    }
}
