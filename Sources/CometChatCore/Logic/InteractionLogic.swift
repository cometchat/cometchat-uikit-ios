import Foundation

// Behaviour extracted as pure functions so it can be tested without a view.
//
// These were previously inline in view bodies, where the only way to verify them
// was to look — and looking is exactly what missed them.

public enum SelectionLogic {
    /// `.single` replaces, `.multiple` accumulates, `.disabled` is inert.
    public static func toggled(_ current: Set<String>, id: String,
                               mode: SelectionMode) -> Set<String> {
        switch mode {
        case .disabled: return current
        case .single:   return [id]
        case .multiple:
            var next = current
            if next.contains(id) { next.remove(id) } else { next.insert(id) }
            return next
        }
    }
}

public enum RowRules {
    /// Whether the row draws a receipt.
    ///
    /// The receipt is for **our** last message, so whether *we* have unread messages from the
    /// other party is a separate fact and Android never crosses the two: `hideReceipts`, and
    /// `MessageReceiptUtils.shouldHideReceipt` on the message, are the whole rule
    /// (CLI:249–258). The mapper answers the second half, so a non-nil `receipt` already
    /// means "shown".
    ///
    /// v6 also required `unreadCount == 0`, which hid the tick on our own last message
    /// whenever the other party had since replied — the common case in an active chat
    /// (android-bugs C6; v5 does not suppress it either).
    public static func showsReceipt(receipt: ReceiptState?, unreadCount: Int,
                                    hideReceipts: Bool) -> Bool {
        !hideReceipts && receipt != nil
    }
}

/// What the avatar's badge shows.
///
/// Android models it as one `StatusIndicator` for both kinds of conversation and draws nothing
/// for `OFFLINE` or `PUBLIC_GROUP` (CLI:100–118) — so presence and group type share one slot at
/// the avatar's bottom-trailing corner and can never collide. iOS v6 had the dot there but put
/// the group type beside the title instead, where v5 and Android both put nothing (G9).
public enum ConversationStatusIndicator: String, Equatable, Sendable, CaseIterable {
    case none, online, privateGroup, protectedGroup
}

public extension RowRules {
    /// Android `getStatusIndicatorFromConversation` (CLI:128–165). `hideUserStatus` reads as
    /// "offline" and `hideGroupType` as "a public group", which is how Android silences each
    /// of them — so neither flag needs a second code path.
    static func statusIndicator(for conversation: ChatConversation,
                                hideUserStatus: Bool,
                                hideGroupType: Bool) -> ConversationStatusIndicator {
        switch conversation.kind {
        case .user(let user):
            return (!hideUserStatus && user.isOnline) ? .online : .none
        case .group(let group):
            guard !hideGroupType else { return .none }
            switch group.type {
            case .private:  return .privateGroup
            case .password: return .protectedGroup
            case .public:   return .none
            }
        }
    }
}

/// When a scroll-to-top request is obeyed.
///
/// Both Android toolkits agree and both apply the rule in the **view**, not the view model:
/// Compose checks `listState.firstVisibleItemIndex < 3` (`ConversationListContent.kt:135`) and
/// the Kotlin View toolkit `findFirstVisibleItemPosition() < 3` (`CometChatConversations.kt:897`).
/// Without it, a reader scrolled down loses their place whenever any conversation anywhere
/// receives a message — which is what iOS v6 did, because it scrolled on every token.
public enum ScrollRules {
    /// How near the top the list must be for a scroll request to be obeyed.
    public static let nearTopRows = 3

    /// The UIKit form: the index of the first visible row, or `nil` when nothing is visible
    /// yet (an empty or not-yet-laid-out table is at the top).
    public static func returnsToTop(firstVisibleRow: Int?) -> Bool {
        (firstVisibleRow ?? 0) < nearTopRows
    }

    /// The SwiftUI form: the id of the top visible row.
    ///
    /// Android counts rows in a list whose item 0 is the first conversation — its title and
    /// search box are a toolbar above the list — and so does this: an id that is not a
    /// conversation (a header row, when the list has one) and an id that is not in the list at
    /// all both count as the top, and the third conversation is still near it. The index used
    /// to be offset by one for that header, so the SwiftUI list refused the third conversation
    /// that the UIKit list and both Android toolkits obey.
    public static func returnsToTop(topVisibleID: String?,
                                    entries: [ConversationListEntry]) -> Bool {
        guard let topVisibleID,
              let index = entries.firstIndex(where: { $0.id == topVisibleID })
        else { return true }
        return index < nearTopRows
    }
}
