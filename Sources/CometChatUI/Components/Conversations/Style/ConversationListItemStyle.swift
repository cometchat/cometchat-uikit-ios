import SwiftUI

public struct ConversationListItemStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    public var selectedBackgroundColor: Color?
    public var titleColor: Color?
    public var titleFont: Font?
    public var subtitleColor: Color?
    public var subtitleFont: Font?
    public var messageTypeIconTint: Color?
    public var separatorColor: Color?
    public var separatorHeight: CGFloat?
    public var avatarStyle: AvatarStyle?
    public var badgeStyle: BadgeStyle?
    public var dateStyle: DateStyle?
    public var receiptStyle: ReceiptStyle?
    /// The avatar's badge — presence and group type share it (Compose's
    /// `statusIndicatorStyle` on the same style object).
    public var statusIndicatorStyle: StatusIndicatorStyle?
    /// The pin glyph beside the unread badge. Android tints it `textColorSecondary`
    /// (CLI:265–290); unset falls back to the date's colour, as v5 tints it.
    public var pinIconTint: Color?
    public init(backgroundColor: Color? = nil, selectedBackgroundColor: Color? = nil,
                titleColor: Color? = nil, titleFont: Font? = nil,
                subtitleColor: Color? = nil, subtitleFont: Font? = nil,
                messageTypeIconTint: Color? = nil, separatorColor: Color? = nil,
                separatorHeight: CGFloat? = nil, avatarStyle: AvatarStyle? = nil,
                badgeStyle: BadgeStyle? = nil, dateStyle: DateStyle? = nil,
                receiptStyle: ReceiptStyle? = nil,
                statusIndicatorStyle: StatusIndicatorStyle? = nil,
                pinIconTint: Color? = nil) {
        self.statusIndicatorStyle = statusIndicatorStyle; self.pinIconTint = pinIconTint
        self.backgroundColor = backgroundColor; self.selectedBackgroundColor = selectedBackgroundColor
        self.titleColor = titleColor; self.titleFont = titleFont
        self.subtitleColor = subtitleColor; self.subtitleFont = subtitleFont
        self.messageTypeIconTint = messageTypeIconTint
        self.separatorColor = separatorColor; self.separatorHeight = separatorHeight
        self.avatarStyle = avatarStyle; self.badgeStyle = badgeStyle
        self.dateStyle = dateStyle; self.receiptStyle = receiptStyle
    }
}

public struct ResolvedListItemStyle {
    public let backgroundColor, selectedBackgroundColor: Color
    public let titleColor: Color, titleFont: Font
    public let subtitleColor: Color, subtitleFont: Font
    public let messageTypeIconTint: Color
    public let separatorColor: Color, separatorHeight: CGFloat
    public let avatarSize: CGFloat, avatarBackground: Color, avatarTextColor: Color, avatarFont: Font
    public let badgeBackground: Color, badgeTextColor: Color, badgeFont: Font
    public let dateColor: Color, dateFont: Font
    public let receiptSent, receiptDelivered, receiptRead: Color
    /// `nil` unless the style sets `ReceiptStyle.failedTint`: v5's error art keeps its own red
    /// (`ReceiptStyle.swift:16`, `.alwaysOriginal`). Set, it tints the mark like the others.
    public let receiptFailed: Color?
    /// The avatar's badge. One slot for presence and group type, as Android has it.
    public let statusSize, statusRingWidth: CGFloat
    public let statusRingColor, onlineColor, privateGroupColor, protectedGroupColor,
               statusGlyphTint: Color
    public let privateGroupIcon, protectedGroupIcon: Image?
    public let pinIconTint: Color
    /// A mention in the preview line — v5's `conversationListTextStyle`
    /// (`CometChatMentionsFormatter.swift:39–46`): someone else in `primary` over 20 % of it;
    /// the logged-in user and mention-all in `warning` over 20 %. The weight is the line's own.
    /// `CometChatConversationsStyle.mentionTextColor` / `mentionBackgroundColor` restyle the
    /// first pair, as Compose's `mentionStyle` sets `conversationTagStyle`.
    public let mentionColor, mentionBackgroundColor: Color
    public let selfMentionColor, selfMentionBackgroundColor: Color

    init(_ s: ConversationListItemStyle, theme: CometChatTheme, colorScheme: ColorScheme,
         mentionTextColor: Color? = nil, mentionBackgroundColor: Color? = nil) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        mentionColor = mentionTextColor ?? c.primary
        self.mentionBackgroundColor = mentionBackgroundColor ?? (mentionTextColor ?? c.primary).opacity(0.2)
        selfMentionColor = c.warning
        selfMentionBackgroundColor = c.warning.opacity(0.2)
        backgroundColor = s.backgroundColor ?? .clear
        selectedBackgroundColor = s.selectedBackgroundColor ?? c.extendedPrimary50
        titleColor = s.titleColor ?? c.textPrimary
        titleFont = s.titleFont ?? t.heading4Medium
        subtitleColor = s.subtitleColor ?? c.textSecondary
        subtitleFont = s.subtitleFont ?? t.caption1Regular
        messageTypeIconTint = s.messageTypeIconTint ?? c.iconTintSecondary
        separatorColor = s.separatorColor ?? c.strokeLight
        separatorHeight = s.separatorHeight ?? 1
        let a = s.avatarStyle ?? .init()
        avatarSize = a.size ?? 48                       // Android: avatarSize = 48.dp
        avatarBackground = a.backgroundColor ?? c.avatarFallbackBackground
        avatarTextColor = a.textColor ?? c.avatarFallbackText
        avatarFont = a.font ?? t.heading2Bold           // v5 `AvatarStyle.textFont`; Android heading2Bold
        let b = s.badgeStyle ?? .init()
        badgeBackground = b.backgroundColor ?? c.primary
        // v5's badge text is `buttonIconColor`, white in both modes (BadgeCountStyle.swift:18-21);
        // `textWhite` is #141414 in dark (appearance spec 21.1).
        badgeTextColor = b.textColor ?? c.primaryButtonIconTint
        badgeFont = b.font ?? t.caption2Bold
        let d = s.dateStyle ?? .init()
        dateColor = d.textColor ?? c.textSecondary
        dateFont = d.font ?? t.caption2Regular
        let r = s.receiptStyle ?? .init()
        receiptSent = r.sentTint ?? c.iconTintSecondary
        receiptDelivered = r.deliveredTint ?? c.iconTintSecondary
        receiptRead = r.readTint ?? c.messageRead
        receiptFailed = r.failedTint
        let si = s.statusIndicatorStyle ?? .init()
        // v5's badge: 12 pt with a 2 pt ring the colour of the row behind it, `success` for a
        // private group and `warning` for a protected one, glyphs `shield.fill` / `lock.fill`
        // (V5:39–40, 445–470). The same numbers the message header's badge uses.
        statusSize = si.size ?? 12
        statusRingWidth = si.strokeWidth ?? 2
        statusRingColor = si.strokeColor ?? c.background1
        onlineColor = si.backgroundColor ?? c.success
        privateGroupColor = si.backgroundColor ?? c.success
        protectedGroupColor = si.backgroundColor ?? c.warning
        statusGlyphTint = c.white
        privateGroupIcon = si.privateGroupIcon
        protectedGroupIcon = si.protectedGroupIcon
        pinIconTint = s.pinIconTint ?? (d.textColor ?? c.textSecondary)
    }
}
