import SwiftUI
import CometChatCore

/// A Chats-section hit — v5 §3.2, measured off `resultsConversationItem`.
///
/// 72 pt at the recorded data: a **48 pt** avatar (not the list item's 40, which Search overrides),
/// 16 pt leading, 12 pt to the text stack, the title and subtitle 5 pt apart, and a trailing
/// column holding the date over an unread badge.
struct SearchConversationRow: View {
    let conversation: ChatConversation
    let keyword: String
    let style: ResolvedSearchRowStyle
    /// How a conversation row's date reads. A CLOSURE, as the Conversations row takes it, because
    /// `dateTimeFormatter` reaches conversation rows and the sticky day header and **nothing
    /// else** — a message row's date is the mapper's, on `SearchRowText`, and is a fixed pattern
    /// there (register S8, copied from Android).
    let dateText: (Date) -> String
    var hideUserStatus = false
    var hideGroupType = false
    /// The four section slots. Each replaces its own piece and leaves the rest of the row alone —
    /// the whole-row slot, which shadows all four, is the screen's business.
    var leadingView: ((ChatConversation) -> AnyView)?
    var titleView: ((ChatConversation) -> AnyView)?
    var subtitleView: ((ChatConversation) -> AnyView)?
    var trailingView: ((ChatConversation) -> AnyView)?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let leadingView { leadingView(conversation) } else { avatar }
            VStack(alignment: .leading, spacing: 5) {
                if let titleView {
                    titleView(conversation)
                } else {
                    Text(SearchHighlight.applied(conversation.title, keyword: keyword,
                                                 base: style.typography.heading4Medium,
                                                 baseColor: style.conversationTitleTextColor,
                                                 color: style.highlightTextColor,
                                                 font: style.typography.heading4Bold))
                        .lineLimit(1)
                }
                if let subtitleView { subtitleView(conversation) } else { subtitle }
            }
            Spacer(minLength: 8)
            if let trailingView { trailingView(conversation) } else { trailing }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: Avatar and its indicator

    private var avatar: some View {
        CometChatAvatar(title: conversation.title, url: conversation.avatarURL,
                        size: SearchMetrics.conversationAvatar,
                        backgroundColor: style.avatarBackground,
                        textColor: style.avatarTextColor,
                        font: style.typography.heading2Bold)   // v5 `AvatarStyle.textFont`
            .overlay(alignment: .bottomTrailing) { indicator }
    }

    /// v5 §3.2: a user shows the online dot unless `hideUserStatus`; a public group shows nothing;
    /// a private or password-protected group shows its badge unless `hideGroupType`. 14 × 14,
    /// pinned to the avatar's trailing−1 / bottom.
    @ViewBuilder private var indicator: some View {
        switch conversation.kind {
        case let .user(user):
            if !hideUserStatus, user.isOnline {
                CometChatStatusIndicator(isOnline: true, ringColor: style.background,
                                         color: style.onlineColor)
                    .frame(width: 14, height: 14)
                    // v5 pins the indicator to the avatar's trailing −1. NOT `.offset(x:)`:
                    // an absolute horizontal displacement does not mirror, so in a
                    // right-to-left layout the dot would hang off the wrong edge. Padding is
                    // direction-aware. (`RTLTests` fails the build on the offset, which is how
                    // this was caught.)
                    .padding(.trailing, -1)
            }
        case let .group(group):
            if !hideGroupType {
                // `init?` returns nil for a public group, which is exactly v5's rule — a public
                // group shows no indicator at all.
                CometChatGroupTypeBadge(type: group.type, size: 14, ringWidth: 1,
                                        ringColor: style.background,
                                        discColor: group.type == .password
                                            ? style.protectedGroupColor : style.onlineColor,
                                        glyphTint: style.background)
                    .padding(.trailing, -1)
            }
        }
    }

    // MARK: Subtitle

    /// A conversation with **no last message draws no subtitle** (register S14), and its date and
    /// badge still come from `updatedAt` and `unreadCount` — as v5 does. Android's other half of
    /// S14 is a `RecyclerView` stale-cell artifact and is unreachable in a value-rendered row.
    @ViewBuilder private var subtitle: some View {
        if let preview = conversation.lastMessage {
            HStack(spacing: 4) {
                // The receipt and the type glyph are alternatives, never both: v5 draws the
                // receipt when the last message is mine, and the type icon otherwise.
                if let receipt = conversation.receipt {
                    CometChatReceipts(state: receipt, colors: style.colors)
                } else if let type = preview.messageType {
                    MessageTypeGlyph(type: type, tint: style.conversationSubtitleTextColor)
                }
                Text(SearchHighlight.applied(style.prefixed(preview.text,
                                                            with: preview.senderPrefix),
                                             keyword: keyword,
                                             base: style.typography.bodyRegular,
                                             baseColor: style.conversationSubtitleTextColor,
                                             color: style.highlightTextColor,
                                             font: style.typography.bodyBold))
                    .lineLimit(1)
            }
        }
    }

    // MARK: Trailing

    /// The date over the unread badge, 8 pt apart — v5's column.
    private var trailing: some View {
        VStack(alignment: .trailing, spacing: 8) {
            Text(dateText(conversation.updatedAt))
                .font(style.typography.caption1Regular)
                .foregroundStyle(style.conversationDateTextColor)
            CometChatBadgeCount(count: conversation.unreadCount,
                                 font: style.typography.caption1Medium,
                                 textColor: style.badgeTextColor,
                                 background: style.badgeBackgroundColor)
        }
    }
}
