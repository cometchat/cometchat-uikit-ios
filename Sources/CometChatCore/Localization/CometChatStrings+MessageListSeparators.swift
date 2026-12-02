import Foundation

// The separators' accessibility descriptions. Compose writes all three in hardcoded English, with
// no string resource behind them (`MessageListHelpers.kt:71`, `:436`, `:488`) — copied as they are,
// not localised (android-bugs.md L83). Kept here rather than in a view, so a later decision to
// localise them touches one file. The visible labels are localised: `today`, `yesterday` and
// `newMessagesSeparator` (`CometChatStrings+MessageList.swift`).

extension CometChatStrings {
    /// An inline date separator — Compose's `"Date separator: $formattedDate"` (`MessageListHelpers.kt:71`).
    public static func dateSeparatorAccessibilityLabel(_ date: String) -> String { "Date separator: \(date)" }
    /// The sticky date over the list — Compose's `"Current date: $formattedDate"` (`:436`).
    public static func stickyDateAccessibilityLabel(_ date: String) -> String { "Current date: \(date)" }
    /// The unread separator — Compose's `"New messages separator"` (`:488`).
    public static var newMessagesSeparatorAccessibilityLabel: String { "New messages separator" }
}
