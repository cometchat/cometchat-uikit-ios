import SwiftUI
import CometChatCore

// The sticky date (state 7) — Compose's rule, restated over flat rows (plan D1).
//
// Compose draws a message's date separator and unread separator inside that message's
// `LazyColumn` item (`CometChatMessageList.kt:1876-1898`); ours are rows of their own. So
// "the topmost visible item" in Compose is here "the message the topmost visible row belongs
// to": the row itself, or, for a separator, the message it sits over. With that one mapping
// every rule is Compose's:
//
// - Shown when `!hideStickyDate`, there are messages and the list is scrollable — its content
//   is taller than the viewport, even while resting on the first row (`:2031`). A list that
//   fits shows its inline separators and no sticky date. `hideDateSeparator` does not hide it.
// - Its text is the owning message's day, resolved from that message's own timestamp
//   (`:1775-1785`, `:2032-2038`) — android-bugs.md L82.
// - Scrollable, the owning message's own date separator is drawn at zero opacity — still laid
//   out, so hiding it cannot move the rows and change the top row back (the oscillation Compose's
//   comment records, `:1840-1851`, `isDateSeparatorHiddenByStickyHeader`
//   `MessageListHelpers.kt:680-693`). Plan D1's straightforward approach is exactly this; nothing
//   more was needed. It happens whether or not the sticky date is shown — android-bugs.md L80.

enum StickyDate {

    /// The index in `entries` of the message the row `topID` belongs to. `nil` for no row
    /// reported yet, or a row no longer present.
    static func ownerIndex(of topID: String?, in entries: [MessageListEntry]) -> Int? {
        guard let topID, let row = entries.firstIndex(where: { $0.id == topID }) else { return nil }
        return entries[row...].firstIndex { $0.message != nil }
    }

    /// The sticky date's text, or `nil` when it is not shown.
    ///
    /// - Parameters:
    ///   - entries: every row, before the visibility flags drop any — the sticky date reads its
    ///     day even with `hideDateSeparator` set.
    ///   - labels: the list's own `dateFormat` / `dateTimeFormatter`, when it was given either;
    ///     otherwise the day's separator already carries the text the builder resolved.
    static func label(entries: [MessageListEntry], topID: String?, scrollable: Bool,
                      labels: DateSeparatorLabels?, calendar: Calendar = .current) -> String? {
        guard scrollable else { return nil }
        // No row reported: Compose falls back to the oldest message (`:1779-1781`).
        guard let owner = ownerIndex(of: topID, in: entries) ?? entries.firstIndex(where: { $0.message != nil }),
              let message = entries[owner].message else { return nil }
        if let labels { return labels.label(for: message.sentAt, calendar: calendar) }
        for entry in entries[...owner].reversed() {
            if case .dateSeparator(let d) = entry { return d.label }
        }
        return nil
    }

    /// The id of the date separator drawn at zero opacity: the owning message's own, while the
    /// list is scrollable. `nil` before a row is reported (Compose's `firstVisibleIndex == null`).
    static func coveredSeparatorID(entries: [MessageListEntry], topID: String?, scrollable: Bool) -> String? {
        guard scrollable, let owner = ownerIndex(of: topID, in: entries) else { return nil }
        var i = owner - 1
        while i >= 0 {
            switch entries[i] {
            case .unreadSeparator: i -= 1
            case .dateSeparator: return entries[i].id
            case .message: return nil
            }
        }
        return nil
    }
}

// MARK: - Views

/// What the sticky date shows, kept out of the scroll body's own state (see `sticky` there).
@MainActor @Observable
final class StickyDateState {
    /// The row crossing the top of what a reader sees.
    var topID: String?
    /// Compose's `isListScrollable`.
    var scrollable = false
    /// The date separator drawn at zero opacity.
    var coveredID: String?
}

/// A row's opacity: zero for the separator the sticky date covers.
struct CoveredBySticky: ViewModifier {
    let id: String
    let sticky: StickyDateState

    func body(content: Content) -> some View {
        content.opacity(sticky.coveredID == id ? 0 : 1)
    }
}

/// The sticky date over the list: the day of the top row, whenever the list is scrollable
/// (`StickyDate.label`). Compose exposes it to accessibility as "Current date: …" (L83).
struct StickyDateOverlay: View {
    let sticky: StickyDateState
    let show: Bool
    let entries: [MessageListEntry]
    let labels: DateSeparatorLabels?
    let style: ResolvedDateSeparatorStyle
    /// Glass on the glass path, as the inline separators (plan D7).
    var material = false

    var body: some View {
        if show, let label = StickyDate.label(entries: entries, topID: sticky.topID,
                                              scrollable: sticky.scrollable, labels: labels) {
            DateSeparatorView(label: label, style: style,
                              accessibilityText: CometChatStrings.stickyDateAccessibilityLabel(label),
                              material: material)
                .allowsHitTesting(false)
                .accessibilityIdentifier("cometchat.messageList.stickyDate")
        }
    }
}
