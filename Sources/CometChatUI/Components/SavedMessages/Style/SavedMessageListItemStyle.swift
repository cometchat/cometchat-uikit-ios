import SwiftUI
import CometChatCore

/// The Saved Messages row's style — Conversations' field names (SM-D12), only what a saved row
/// draws. Sparse: every field is optional and resolved against the theme at render.
public struct SavedMessageListItemStyle: Equatable, Sendable {
    /// Default `.clear` (v5 `listItemBackground`).
    public var backgroundColor: Color?
    /// Default `textPrimary` (v5 `listItemTitleTextColor`).
    public var titleColor: Color?
    /// Default `heading4Medium` (v5 `listItemTitleFont`).
    public var titleFont: Font?
    /// Default `textSecondary` — the prefix and the text (v5 `listItemSubTitleTextColor`).
    public var subtitleColor: Color?
    /// Default `bodyRegular`; the prefix is its `.bold()` (v5 `listItemSubTitleFont`).
    public var subtitleFont: Font?
    /// Default `iconTintSecondary` (v5 `messageTypeImageTint`).
    public var messageTypeIconTint: Color?
    /// Size 48 unless set (v5's `avatarStyle`).
    public var avatarStyle: AvatarStyle?
    /// Default `caption1Regular` / `textSecondary` (v5's `dateStyle`).
    public var dateStyle: DateStyle?

    public init(backgroundColor: Color? = nil, titleColor: Color? = nil, titleFont: Font? = nil,
                subtitleColor: Color? = nil, subtitleFont: Font? = nil, messageTypeIconTint: Color? = nil,
                avatarStyle: AvatarStyle? = nil, dateStyle: DateStyle? = nil) {
        self.backgroundColor = backgroundColor; self.titleColor = titleColor; self.titleFont = titleFont
        self.subtitleColor = subtitleColor; self.subtitleFont = subtitleFont
        self.messageTypeIconTint = messageTypeIconTint; self.avatarStyle = avatarStyle
        self.dateStyle = dateStyle
    }
}

/// The row's style, resolved once per body.
package struct ResolvedSavedMessageListItemStyle {
    public let backgroundColor: Color
    public let titleColor: Color, titleFont: Font
    public let subtitleColor: Color, subtitleFont: Font
    public let messageTypeIconTint: Color
    public let avatarSize: CGFloat, avatarBackground: Color, avatarTextColor: Color, avatarFont: Font
    public let dateColor: Color, dateFont: Font

    public init(_ s: SavedMessageListItemStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        backgroundColor = s.backgroundColor ?? .clear                    // V5S :107
        titleColor = s.titleColor ?? c.textPrimary                       // V5S :95
        titleFont = s.titleFont ?? t.heading4Medium                      // V5S :98
        subtitleColor = s.subtitleColor ?? c.textSecondary               // V5S :101
        subtitleFont = s.subtitleFont ?? t.bodyRegular                   // V5S :104
        messageTypeIconTint = s.messageTypeIconTint ?? c.iconTintSecondary   // V5S :129
        let a = s.avatarStyle ?? .init()
        avatarSize = a.size ?? 48                                        // V5SM :308-309
        avatarBackground = a.backgroundColor ?? c.avatarFallbackBackground   // V5SM :306, v5 `AvatarStyle`
        avatarTextColor = a.textColor ?? c.avatarFallbackText
        avatarFont = a.font ?? t.heading2Bold
        let d = s.dateStyle ?? .init()
        dateColor = d.textColor ?? c.textSecondary                       // V5SM :131
        dateFont = d.font ?? t.caption1Regular                           // V5SM :132
    }
}
