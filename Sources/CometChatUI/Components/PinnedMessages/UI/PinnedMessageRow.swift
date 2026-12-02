import SwiftUI
import CometChatCore

/// One pinned message: the message list's own bubble — Saved Messages' standalone
/// ``CometChatMessageBubble`` (message-list satellites, batch §2.1), which draws the list's row — on
/// the **leading** side whoever sent it, an own message in the outgoing colours, under a
/// "name • date" header (`PinnedMessagesAdapter.kt:146-250`). No quoted parent and no "N replies"
/// row (KA `:188-194`); reactions show and do nothing; no receipt (D11).
///
/// The standalone bubble answers no touch, so a tap anywhere on the row is the row's (ruling D7).
struct PinnedMessageRow: View {
    let message: ChatMessage
    let currentUserID: String?
    let factory: (any BubbleFactory)?
    let style: ResolvedPinnedMessagesStyle
    let dateText: String
    let timeText: (ChatMessage) -> String

    var body: some View {
        let colours = PinnedMessagesText.colourAlignment(message, currentUserID: currentUserID)
        CometChatMessageBubble(message: message, alignment: colours, factory: factory,
                               style: style.messageListStyle,
                               hideReceipts: true, hideThreadView: true,
                               // Every row shows its avatar, 1-1 included (KA `:186`, LEFT alignment).
                               showAvatar: true, showSenderName: false,
                               timeText: timeText,
                               layoutAlignment: colours == .centred ? nil : .incoming,
                               hideReplyView: true,
                               headerView: { _, _ in AnyView(header) })
    }

    /// "Alice • 01/01/25" — Android's custom header (`cometchat_pinned_message_header.xml`),
    /// v5's name font and colour.
    private var header: some View {
        HStack(spacing: 4) {
            Text(PinnedMessagesText.senderName(message, currentUserID: currentUserID))
                .font(style.senderNameFont).foregroundStyle(style.senderNameColor)
                .lineLimit(1)
                .layoutPriority(0)
            if !dateText.isEmpty {
                Text(PinnedMessagesText.separator)
                    .font(style.dateFont).foregroundStyle(style.dateColor)
                    .accessibilityHidden(true)
                Text(dateText)
                    .font(style.dateFont).foregroundStyle(style.dateColor)
                    .lineLimit(1).fixedSize()
                    .layoutPriority(1)
            }
        }
        .accessibilityIdentifier("cometchat.pinnedMessages.row.header")
    }
}
