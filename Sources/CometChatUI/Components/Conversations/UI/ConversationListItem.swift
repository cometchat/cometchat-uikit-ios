import SwiftUI

// The row. Content layer — deliberately NOT glass (plan §7.5 rule 1).

public struct ConversationListItem: View {
    private let conversation: ChatConversation
    /// Set when the caller already resolved a style — the internal path, where
    /// `CometChatConversations` resolves once and reuses it for every row.
    private let providedStyle: ResolvedListItemStyle?
    /// Set on the public path. Resolution is deferred to `body` because it
    /// needs the theme and colour scheme, which only exist in the environment.
    private let sparseStyle: ConversationListItemStyle
    private let isSelected: Bool
    private let hideUserStatus: Bool
    private let hideGroupType: Bool
    private let hideReceipts: Bool
    private let dateTimeFormatter: (Date) -> String
    private let selectionMode: SelectionMode
    private let leadingView: ((ChatConversation) -> AnyView)?
    private let titleView: ((ChatConversation) -> AnyView)?
    private let subtitleView: ((ChatConversation) -> AnyView)?
    private let trailingView: ((ChatConversation) -> AnyView)?

    /// Build a row against the ambient theme.
    ///
    /// Parity: Android's `CometChatConversationListItem` is public and takes
    /// `style: CometChatConversationListItemStyle = .default()`. This is the
    /// same entry point — a **sparse** style whose unset properties fall back
    /// to the theme at render time, so "the standard row, one colour changed"
    /// is a one-liner instead of a reimplementation.
    ///
    /// ```swift
    /// ConversationListItem(conversation: c)
    /// ConversationListItem(conversation: c, style: .init(titleColor: .red))
    /// ```
    /// A row in a given selection state, for tests — the public initialiser's `isSelected`
    /// with a name that cannot be mistaken for the shipping API.
    init(conversation: ChatConversation, selectionMode: SelectionMode,
         isSelectedForTesting: Bool) {
        self.init(conversation: conversation, isSelected: isSelectedForTesting,
                  selectionMode: selectionMode)
    }

    public init(conversation: ChatConversation,
                style: ConversationListItemStyle = .init(),
                isSelected: Bool = false, hideUserStatus: Bool = false,
                hideGroupType: Bool = false, hideReceipts: Bool = false,
                dateTimeFormatter: ((Date) -> String)? = nil,
                selectionMode: SelectionMode = .disabled,
                leadingView: ((ChatConversation) -> AnyView)? = nil,
                titleView: ((ChatConversation) -> AnyView)? = nil,
                subtitleView: ((ChatConversation) -> AnyView)? = nil,
                trailingView: ((ChatConversation) -> AnyView)? = nil) {
        self.init(conversation: conversation,
                  providedStyle: nil, sparseStyle: style,
                  isSelected: isSelected, hideUserStatus: hideUserStatus,
                  hideGroupType: hideGroupType, hideReceipts: hideReceipts,
                  dateTimeFormatter: dateTimeFormatter ?? { RelativeDateFormatter.string(for: $0) },
                  selectionMode: selectionMode,
                  leadingView: leadingView, titleView: titleView,
                  subtitleView: subtitleView, trailingView: trailingView)
    }

    /// Internal fast path: `CometChatConversations` resolves the style once for
    /// the whole list rather than per row.
    init(conversation: ChatConversation, style: ResolvedListItemStyle,
         isSelected: Bool = false, hideUserStatus: Bool = false,
         hideGroupType: Bool = false, hideReceipts: Bool = false,
         dateTimeFormatter: @escaping (Date) -> String,
         selectionMode: SelectionMode = .disabled,
         leadingView: ((ChatConversation) -> AnyView)? = nil,
         titleView: ((ChatConversation) -> AnyView)? = nil,
         subtitleView: ((ChatConversation) -> AnyView)? = nil,
         trailingView: ((ChatConversation) -> AnyView)? = nil) {
        self.init(conversation: conversation,
                  providedStyle: style, sparseStyle: .init(),
                  isSelected: isSelected, hideUserStatus: hideUserStatus,
                  hideGroupType: hideGroupType, hideReceipts: hideReceipts,
                  dateTimeFormatter: dateTimeFormatter, selectionMode: selectionMode,
                  leadingView: leadingView, titleView: titleView,
                  subtitleView: subtitleView, trailingView: trailingView)
    }

    private init(conversation: ChatConversation,
                 providedStyle: ResolvedListItemStyle?,
                 sparseStyle: ConversationListItemStyle,
                 isSelected: Bool, hideUserStatus: Bool,
                 hideGroupType: Bool, hideReceipts: Bool,
                 dateTimeFormatter: @escaping (Date) -> String,
                 selectionMode: SelectionMode,
                 leadingView: ((ChatConversation) -> AnyView)?,
                 titleView: ((ChatConversation) -> AnyView)?,
                 subtitleView: ((ChatConversation) -> AnyView)?,
                 trailingView: ((ChatConversation) -> AnyView)?) {
        self.conversation = conversation
        self.providedStyle = providedStyle
        self.sparseStyle = sparseStyle
        self.isSelected = isSelected
        self.hideUserStatus = hideUserStatus; self.hideGroupType = hideGroupType
        self.hideReceipts = hideReceipts; self.dateTimeFormatter = dateTimeFormatter
        self.selectionMode = selectionMode
        self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Resolved against the environment, so the public initialiser can take a
    /// sparse style without needing a theme at construction time. Only valid
    /// during `body`, which is the only place it is read.
    private var style: ResolvedListItemStyle {
        providedStyle ?? ResolvedListItemStyle(sparseStyle, theme: theme, colorScheme: colorScheme)
    }

    // FIX (2026-08-11): emoji have a taller line box than text, so a mixed list
    // had visibly uneven rows. The text block gets a height that scales with
    // Dynamic Type but NOT with content, which keeps rows uniform while still
    // growing to AX3.
    @ScaledMetric(relativeTo: .body) private var textBlockHeight: CGFloat = 44
    @ScaledMetric(relativeTo: .body) private var rowMinHeight: CGFloat = 72
    /// v5's 12 pt pin square (`max(12, dateFont × 0.9)`, V5U:59), scaled with the text size — the
    /// UIKit row's `pinSize(_:)` over the same 12.
    @ScaledMetric(relativeTo: .caption2) private var pinSize: CGFloat = 12

    public var body: some View {
        Group {
            // At accessibility sizes a fixed date column starves the title —
            // "Alice Nguyen" truncated to "Alice N…" at AX3. iOS reflows list
            // rows vertically instead of squeezing them, so this does too.
            if dynamicTypeSize.isAccessibilitySize { verticalLayout } else { horizontalLayout }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)       // Android: 16 × 12
        .frame(minHeight: rowMinHeight)                        // 48 avatar + 12×2
        .background(isSelected ? style.selectedBackgroundColor : style.backgroundColor)
        .contentShape(.rect)
        // `.ignore`, not `.combine`, because the row supplies its OWN label on the
        // next line. `.combine` merges every child's label into one — and then the
        // explicit label discards that merge, so the merging was pure cost.
        //
        // The cost was not zero: the merged element spans the whole row, and the
        // accessibility audit evaluates contrast across the merged visual rather
        // than per child. That produced a "Contrast failed" with NO element
        // attached, on one row, at 375pt only, which survived six content-level
        // hypotheses. Every individual element measured above threshold the whole
        // time — because no individual element was ever the problem.
        //
        // VoiceOver output is unchanged: `.ignore` + an explicit label reads the
        // row as one element exactly as before.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(selectionMode != .disabled && isSelected ? [.isSelected] : [])
    }

    private var horizontalLayout: some View {
        let c = theme.colors(for: colorScheme)
        return HStack(spacing: 12) {                           // Android: 12.dp
            selectionIndicator
            leading(c)
            VStack(alignment: .leading, spacing: 2) {          // Android: 2.dp
                titleRow
                if let subtitleView { subtitleView(conversation) } else { subtitle }
            }
            .frame(height: textBlockHeight, alignment: .leading)
            Spacer(minLength: 8)
            trailing
        }
    }

    /// Accessibility-size layout: nothing competes for horizontal room, so the
    /// title gets the full width and metadata moves below.
    private var verticalLayout: some View {
        let c = theme.colors(for: colorScheme)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                selectionIndicator
                leading(c)
                titleRow
                Spacer(minLength: 0)
            }
            if let subtitleView { subtitleView(conversation) } else { subtitle }
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    pinGlyph
                    Text(dateTimeFormatter(conversation.updatedAt))
                        .font(style.dateFont).foregroundStyle(style.dateColor)
                }
                Spacer(minLength: 0)
                CometChatBadgeCount(count: conversation.unreadCount, style: style)
            }
        }
    }

    @ViewBuilder private var selectionIndicator: some View {
        if selectionMode != .disabled {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20, weight: .regular))     // Android: 20.dp
                .foregroundStyle(isSelected ? theme.colors(for: colorScheme).primary
                                            : theme.colors(for: colorScheme).strokeDark)
                .accessibilityHidden(true)
        }
    }

    /// What the badge shows, by Android's rule — presence and group type share the one slot.
    private var statusIndicator: ConversationStatusIndicator {
        RowRules.statusIndicator(for: conversation, hideUserStatus: hideUserStatus,
                                 hideGroupType: hideGroupType)
    }

    @ViewBuilder private func leading(_ c: CometChatColorScheme) -> some View {
        leadingView?(conversation) ?? AnyView(
            CometChatAvatar(title: conversation.title, url: conversation.avatarURL, style: style)
                .overlay(alignment: .bottomTrailing) { statusBadge })
    }

    /// Android's status indicator, at the avatar's bottom-trailing corner (CLI:100–118): an
    /// online dot for a user, a shield for a private group, a padlock for a protected one, and
    /// nothing at all otherwise. v6 drew the dot here but put the group type next to the title,
    /// where neither Android nor v5 draws anything (G9).
    @ViewBuilder private var statusBadge: some View {
        switch statusIndicator {
        case .none:
            EmptyView()
        case .online:
            Circle().fill(style.onlineColor)
                .frame(width: style.statusSize, height: style.statusSize)
                .overlay(Circle().stroke(style.statusRingColor, lineWidth: style.statusRingWidth))
                .accessibilityHidden(true)
        case .privateGroup, .protectedGroup:
            let isPrivate = statusIndicator == .privateGroup
            // The same element the message header draws, so the two cannot drift.
            CometChatGroupTypeBadge(
                type: isPrivate ? .private : .password,
                size: style.statusSize, ringWidth: style.statusRingWidth,
                ringColor: style.statusRingColor,
                discColor: isPrivate ? style.privateGroupColor : style.protectedGroupColor,
                glyphTint: style.statusGlyphTint,
                icon: isPrivate ? style.privateGroupIcon : style.protectedGroupIcon)
        }
    }

    /// Just the name.
    ///
    /// The group-type glyph moved to the avatar, where Android and v5 both draw it (G9), and
    /// the mute bell is gone: it was drawn from `isMuted`, which the mapper can only ever set
    /// to `false` because `CometChatSDK.Conversation` has no muted flag — and neither Android
    /// nor v5 draws mute on this row at all (G10, plan D4).
    @ViewBuilder private var titleRow: some View {
        if let titleView { titleView(conversation) } else {
            Text(conversation.title)
                .font(style.titleFont).foregroundStyle(style.titleColor).lineLimit(1)
        }
    }

    @ViewBuilder private var trailing: some View {
        trailingView?(conversation) ?? AnyView(
            // v5's tail (V5U:23–68), as the UIKit row draws it: the pin 4 pt before the date,
            // centred on it, and the badge 8 pt under the date. Android puts the pin under the
            // date instead; appearance is v5's, and both toolkits draw it the one way (Ashfaq,
            // 2026-10-21: "they should be ditto same").
            VStack(alignment: .trailing, spacing: 8) {
                HStack(alignment: .center, spacing: 4) {
                    pinGlyph
                    Text(dateTimeFormatter(conversation.updatedAt))
                        .font(style.dateFont).foregroundStyle(style.dateColor)
                        .lineLimit(1).fixedSize()
                }
                CometChatBadgeCount(count: conversation.unreadCount, style: style)
            })
    }

    @ViewBuilder private var pinGlyph: some View {
        if conversation.isPinned {
            Image(systemName: "pin.fill")
                .resizable()
                .scaledToFit()
                .frame(width: pinSize, height: pinSize)
                .foregroundStyle(style.pinIconTint)
                .accessibilityHidden(true)
        }
    }

    /// Android's typing line, built in Core so the UIKit cell reads the same rule.
    private func typingText(_ typing: TypingState) -> String {
        if case .group = conversation.kind {
            return CometChatStrings.conversationTypingText(users: typing.users, isGroup: true)
        }
        return CometChatStrings.conversationTypingText(users: typing.users, isGroup: false)
    }

    @ViewBuilder private var subtitle: some View {
        if let typing = conversation.typing {
            Text(typingText(typing))
                .font(style.subtitleFont)
                .foregroundStyle(theme.colors(for: colorScheme).primary)
                .lineLimit(1)
        } else if let m = conversation.lastMessage {
            // Android's order, element for element: receipt, bold sender prefix, type glyph,
            // text (CLI:244–283, which notes it matches the View toolkit). v6 drew the glyph
            // first, the prefix inline in the text and the receipt in the trailing column (G8).
            HStack(spacing: 4) {
                if RowRules.showsReceipt(receipt: conversation.receipt,
                                         unreadCount: conversation.unreadCount,
                                         hideReceipts: hideReceipts), let r = conversation.receipt {
                    CometChatReceipts(state: r, style: style)
                }
                if let prefix = m.senderPrefix, !prefix.isEmpty {
                    // Bold, and its own element — Compose draws it with
                    // `fontWeight = Bold` beside the text rather than inside it (CLI:264–271),
                    // and the separator is the translator's (`"%1$@: "`).
                    Text(CometChatStrings.senderPrefix(prefix))
                        .font(style.subtitleFont.bold())
                        .foregroundStyle(style.subtitleColor)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                if let t = m.messageType {
                    MessageTypeGlyph(type: t, tint: style.messageTypeIconTint)
                }
                Text(Self.styledPreview(m.formattedText, style: style))
                    .font(style.subtitleFont)
                    .foregroundStyle(style.subtitleColor)
                    .italic(m.isDeleted)
                    .lineLimit(1)
            }
        }
    }

    /// The preview's text as it draws: every mention run the formatter chain marked takes the
    /// style its slot names — `.conversationSelfTag` (the logged-in user, mention-all) the self
    /// pair, anything else the mention pair — and every other run keeps what the chain gave it,
    /// so a custom formatter's own colours survive. Core marks; this styles (ENG-40716/40717).
    static func styledPreview(_ text: AttributedString, style: ResolvedListItemStyle) -> AttributedString {
        var out = text
        for run in text.runs where run[CometChatMentionAttribute.self] != nil {
            let isSelf = run[CometChatMentionStyleSlotAttribute.self].map { $0 == .conversationSelfTag }
                ?? (run[CometChatSelfMentionAttribute.self] ?? false)
            out[run.range].foregroundColor = isSelf ? style.selfMentionColor : style.mentionColor
            out[run.range].backgroundColor = isSelf ? style.selfMentionBackgroundColor
                                                    : style.mentionBackgroundColor
        }
        return out
    }

    /// What VoiceOver reads for the preview line: the prefix and the text as one sentence,
    /// mirroring Android's `getFormattedSubtitleText` (CU:143–160).
    private func previewText(_ m: LastMessagePreview) -> String {
        guard let prefix = m.senderPrefix, !prefix.isEmpty else { return m.text }
        return CometChatStrings.senderPrefix(prefix) + m.text
    }

    /// Android's row description: name, last message, "N unread messages", and — in selection
    /// mode — the selection state as words, not only as a trait (CLI:560–575, :425–437). The
    /// mute clause went with the bell (plan D4), and the unread clause now uses Android's
    /// string rather than an invented one.
    /// The label the row speaks. Internal so a test can assert it without rendering —
    /// `accessibilityLabel` itself is not readable back off a view.
    var accessibilityLabelForTesting: String { accessibilityLabel }

    private var accessibilityLabel: String {
        var parts = [conversation.title]
        if conversation.isPinned { parts.append(CometChatStrings.pinned) }
        if let typing = conversation.typing { parts.append(typingText(typing)) }
        else if let m = conversation.lastMessage { parts.append(previewText(m)) }
        if conversation.unreadCount > 0 {
            parts.append(CometChatStrings.unreadMessages(conversation.unreadCount))
        }
        let label = parts.joined(separator: ". ")
        guard selectionMode != .disabled else { return label }
        return CometChatStrings.a11yItemWithState(
            label, isSelected ? CometChatStrings.selectedState : CometChatStrings.notSelectedState)
    }
}

// MARK: - Previews
//
// The ROW's own state space, grouped by what varies. The component preview shows
// whole-screen states; this shows every combination a single row can be in —
// which is where layout actually breaks.

private func itemStyle(_ scheme: ColorScheme = .light) -> ResolvedListItemStyle {
    ResolvedConversationsStyle(CometChatConversationsStyle(), theme: CometChatTheme(),
                               colorScheme: scheme, renderPath: .glass).item
}

private func row(_ c: ChatConversation,
                 selected: Bool = false, hideStatus: Bool = false,
                 hideGroup: Bool = false, hideReceipts: Bool = false) -> some View {
    ConversationListItem(conversation: c, style: itemStyle(), isSelected: selected,
                         hideUserStatus: hideStatus, hideGroupType: hideGroup,
                         hideReceipts: hideReceipts, dateTimeFormatter: { _ in "08:53" })
}

private func make(_ id: String, _ title: String,
                  text: String = "Message preview",
                  glyph: MessageTypeIcon? = nil, prefix: String? = nil,
                  deleted: Bool = false, unread: Int = 0,
                  receipt: ReceiptState? = nil, typing: Bool = false,
                  muted: Bool = false, online: Bool = false,
                  group: ChatGroup.GroupType? = nil, avatar: Bool = false) -> ChatConversation {
    ChatConversation(
        id: id,
        kind: group.map { .group(ChatGroup(id: id, name: title, type: $0)) }
              ?? .user(ChatUser(id: id, name: title, isOnline: online)),
        title: title,
        avatarURL: avatar ? URL(string: "poc://avatar/\(id)") : nil,
        lastMessage: .init(text: text, messageType: glyph, senderPrefix: prefix, isDeleted: deleted),
        unreadCount: unread, updatedAt: ChatConversation.sampleEpoch,
        typing: typing ? .someone : nil, receipt: receipt, isMuted: muted)
}

#Preview("Item — subtitle variants") {
    VStack(spacing: 0) {
        row(make("a", "Plain text"))
        Divider()
        row(make("b", "Sender prefix", prefix: "Priya: "))
        Divider()
        row(make("c", "Media glyph", text: "Sent a photo", glyph: .image, prefix: "You: "))
        Divider()
        row(make("d", "Voice note", text: "Voice message", glyph: .voiceNote))
        Divider()
        row(make("e", "Typing", typing: true, online: true))
        Divider()
        row(make("f", "Deleted", text: "", deleted: true))
    }
}

#Preview("Item — trailing: receipts × unread") {
    VStack(spacing: 0) {
        Group {
            row(make("r0", "No receipt, no unread"))
            row(make("r1", "Sending", receipt: .sending))
            row(make("r2", "Sent", receipt: .sent))
            row(make("r3", "Delivered", receipt: .delivered))
            row(make("r4", "Read", receipt: .read))
            row(make("r5", "Failed", receipt: .failed))
        }
        Divider()
        // The rule worth seeing: a receipt is SUPPRESSED when unread > 0 — you
        // don't show a read-state for their message and your unread count at once.
        Group {
            row(make("u1", "Unread 1 + read receipt", unread: 1, receipt: .read))
            row(make("u2", "Unread 42", unread: 42))
            row(make("u3", "Unread capped", unread: 128))
        }
    }
}

#Preview("Item — badges & flags") {
    VStack(spacing: 0) {
        row(make("g0", "Public group", group: .public))
        Divider()
        row(make("g1", "Private group", group: .private))
        Divider()
        row(make("g2", "Password group", group: .password))
        Divider()
        row(make("g3", "Muted", muted: true))
        Divider()
        row(make("g4", "Private + muted + unread", unread: 5, muted: true, group: .private))
    }
}

#Preview("Item — presence & avatar") {
    VStack(spacing: 0) {
        row(make("p0", "Online", online: true))
        Divider()
        row(make("p1", "Offline"))
        Divider()
        row(make("p2", "🎉 emoji only 🚀"))          // initials must read "EO"
        Divider()
        row(make("p3", "日本語のグループ"))
        Divider()
        row(make("p4", "أحمد محمود"))
        Divider()
        row(make("p5", "With image", avatar: true))
    }
}

#Preview("Item — visibility flags") {
    VStack(spacing: 0) {
        row(make("v0", "All shown", unread: 0, receipt: .read, online: true, group: .private))
        Divider()
        row(make("v1", "hideUserStatus", online: true), hideStatus: true)
        Divider()
        row(make("v2", "hideGroupType", group: .private), hideGroup: true)
        Divider()
        row(make("v3", "hideReceipts", receipt: .read), hideReceipts: true)
    }
}

#Preview("Item — selection & extremes") {
    VStack(spacing: 0) {
        row(make("s0", "Unselected"))
        Divider()
        row(make("s1", "Selected"), selected: true)
        Divider()
        row(make("s2", "A conversation title that is far longer than the row can possibly display",
                 text: "And a last message that also runs well past the available width",
                 unread: 9999))
    }
}

#Preview("Item — dark") {
    VStack(spacing: 0) {
        ForEach(ChatConversation.samples) { c in
            ConversationListItem(conversation: c, style: itemStyle(.dark),
                                 dateTimeFormatter: { _ in "08:53" })
            Divider()
        }
    }
    .environment(\.colorScheme, .dark)
    .background(CometChatTheme().dark.background1)
}

#Preview("Item — Dynamic Type AX3") {
    VStack(spacing: 0) {
        row(make("ax0", "Alice Nguyen", unread: 3, receipt: nil, online: true))
        Divider()
        row(make("ax1", "Design Team", prefix: "Priya: ", group: .private))
    }
    .environment(\.dynamicTypeSize, .accessibility3)
}
