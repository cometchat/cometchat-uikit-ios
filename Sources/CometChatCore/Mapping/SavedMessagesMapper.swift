import Foundation
import CometChatSDK

/// Every text decision of a Saved Messages row (savedmessages/CometChatCore.md §4) — the single
/// chokepoint, so both toolkits render the same title, prefix, glyph and stamp.
///
/// Pure: SDK in, value out, with `me` injected so it is testable without a session. `@MainActor`
/// because the full ``ChatMessage`` the row carries is the message list's mapping, which is.
@MainActor
enum SavedMessagesMapper {

    /// The row for `m`, as the Kotlin adapter binds it (`SavedMessagesAdapter.kt:75-161`).
    static func item(_ m: BaseMessage, currentUserUID: String?) -> SavedMessageItem {
        let source = self.source(of: m, currentUserUID: currentUserUID)
        return SavedMessageItem(
            id: m.id,
            message: MessageMapper.chatMessage(m, .init(currentUserUID: currentUserUID)),
            sourceTitle: source.title,
            sourceAvatarURL: source.avatarURL,
            isGroupSource: source.isGroup,
            preview: preview(m, currentUserUID: currentUserUID),
            sentAt: m.sentAt > 0 ? Date(timeIntervalSince1970: TimeInterval(m.sentAt)) : nil)
    }

    // MARK: - Title and avatar (KSA `:139-161`; CSM `:243-254`)

    /// The source conversation: a group's name (else the raw receiver id) and icon; for a 1-1,
    /// the other party — the receiver when I sent it, the sender otherwise — by name, else uid,
    /// else the raw receiver id, with no fetch (SM-SV11, SM-D5). An unresolved source has no
    /// avatar, which draws the title's initials.
    static func source(of m: BaseMessage, currentUserUID: String?)
        -> (title: String, avatarURL: URL?, isGroup: Bool) {
        if m.receiverType == .group {
            let group = m.receiver as? CometChatSDK.Group
            return (group?.name ?? m.receiverUid, UserMapper.url(group?.icon), true)
        }
        // Kotlin compares the sender's uid with the logged-in user's as nullable values, so a
        // message with neither counts as mine; copied.
        let peer: CometChatSDK.User? = m.sender?.uid == currentUserUID
            ? m.receiver as? CometChatSDK.User
            : m.sender
        let title = peer?.name ?? peer?.uid ?? m.receiverUid
        return (title, UserMapper.url(peer?.avatar), false)
    }

    // MARK: - The preview line (KSA `:89-101`, `:122-136`; CSM `:386-396`)

    /// The Conversations preview (``ConversationMapper/preview(_:currentUserUID:isAgentic:)`` —
    /// the deleted copy, the glyph precedence deleted → thread → type, the labels, the group-only
    /// prefix) with the saved-only rule layered on: no prefix yet, not an action, and I sent it →
    /// "You". Out of its home conversation, ownership is not obvious from the title.
    static func preview(_ m: BaseMessage, currentUserUID: String?) -> LastMessagePreview {
        let base = ConversationMapper.preview(m, currentUserUID: currentUserUID)
            ?? LastMessagePreview(text: ConversationMapper.text(for: m, currentUserUID: currentUserUID))
        if let prefix = base.senderPrefix, !prefix.isEmpty { return base }
        if m is ActionMessage { return base }
        guard let me = currentUserUID, m.sender?.uid == me else { return base }
        return LastMessagePreview(text: base.text, messageType: base.messageType,
                                  senderPrefix: CometChatCoreStrings.youTitle, isDeleted: base.isDeleted)
    }
}
