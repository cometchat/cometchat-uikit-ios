import Foundation

// A message row's own accessibility description. Compose builds it in hardcoded English, with no
// string resource behind it — `"$direction message from ${message.sender?.name ?: "Unknown"}"`,
// the direction read from the row's alignment (`MessageListItem.kt:271-278`, set on the row at
// `:351`) — copied as it is, not localised, as the separators' descriptions are
// (`CometChatStrings+MessageListSeparators.swift`, android-bugs.md L83). Kept here rather than in a
// view (bubbles.md B9), so a later decision to localise them touches one file.

extension CometChatStrings {
    /// A row's description — Compose's `"<Incoming|Outgoing|System> message from <name>"`
    /// (`MessageListItem.kt:271-278`). `sender` is Kotlin's `message.sender?.name ?: "Unknown"`,
    /// copied: only a missing sender reads "Unknown", an empty name reads empty. `ChatMessage.sender`
    /// is not optional here, so the "Unknown" branch is Compose's, kept rather than dropped.
    public static func messageRowAccessibilityLabel(alignment: MessageAlignment, sender: String?) -> String {
        let direction = switch alignment {
        case .incoming: "Incoming"
        case .outgoing: "Outgoing"
        case .centred: "System"
        }
        return "\(direction) message from \(sender ?? "Unknown")"
    }
}
