import SwiftUI

/// The suggestion list's style — Compose's `CometChatSuggestionListStyle`
/// (`shared/suggestionlist/CometChatSuggestionListStyle.kt:32-88` at ff3d94b42): its 15
/// properties, its names. The composer's `suggestionListStyle`. The defaults are v5's
/// suggestion view (`CometChatSuggestionView.swift`, `SuggestionViewStyle.swift`,
/// origin/master-v5; appearance spec 4.15) where v5 has the value, Compose's otherwise.
///
/// Sparse: every property is optional and resolved at render, so a style carries only what
/// was changed and the rest follows the theme.
public struct CometChatSuggestionListStyle: Equatable, Sendable {
    /// Fill of the list's card. Default `background1`.
    public var backgroundColor: Color?
    /// The list's border. Default `strokeLight`.
    public var strokeColor: Color?
    /// The list's border width; `0` removes the border. Default 1.
    public var strokeWidth: CGFloat?
    /// The list's corner radius. Default 16.
    public var cornerRadius: CGFloat?
    /// The list's height cap; it scrolls past it. Default 200.
    public var maxHeight: CGFloat?
    /// Fill of each row. Default clear.
    public var itemBackgroundColor: Color?
    /// A row's name. Default `textPrimary`.
    public var itemTextColor: Color?
    /// Font of a row's name. Default `heading4Medium`.
    public var itemTextStyle: Font?
    /// A row's second line — the suggestion's `infoText`, when it has one. Default `textSecondary`.
    public var itemInfoTextColor: Color?
    /// Font of a row's second line. Default `bodyRegular`.
    public var itemInfoTextStyle: Font?
    /// The avatar's colours and font. The size is a fixed 40 unless set. Default v5's avatar:
    /// `extendedPrimary500` fill, `white` initials, `heading2Bold`.
    public var avatarStyle: AvatarStyle?
    /// The loading rows' placeholder shapes. Default `background2`.
    public var shimmerBaseColor: Color?
    /// The band that sweeps over the loading rows (not under Reduce Motion). Default `background1`.
    public var shimmerHighlightColor: Color?
    /// The line between rows. Default `strokeLight`.
    public var separatorColor: Color?
    /// The thickness of the line between rows. Default 0 — v5's list has no separators.
    public var separatorHeight: CGFloat?

    /// Creates a suggestion-list style; every `nil` property takes its theme default at render.
    public init(backgroundColor: Color? = nil, strokeColor: Color? = nil, strokeWidth: CGFloat? = nil,
                cornerRadius: CGFloat? = nil, maxHeight: CGFloat? = nil, itemBackgroundColor: Color? = nil,
                itemTextColor: Color? = nil, itemTextStyle: Font? = nil, itemInfoTextColor: Color? = nil,
                itemInfoTextStyle: Font? = nil, avatarStyle: AvatarStyle? = nil,
                shimmerBaseColor: Color? = nil, shimmerHighlightColor: Color? = nil,
                separatorColor: Color? = nil, separatorHeight: CGFloat? = nil) {
        self.backgroundColor = backgroundColor
        self.strokeColor = strokeColor
        self.strokeWidth = strokeWidth
        self.cornerRadius = cornerRadius
        self.maxHeight = maxHeight
        self.itemBackgroundColor = itemBackgroundColor
        self.itemTextColor = itemTextColor
        self.itemTextStyle = itemTextStyle
        self.itemInfoTextColor = itemInfoTextColor
        self.itemInfoTextStyle = itemInfoTextStyle
        self.avatarStyle = avatarStyle
        self.shimmerBaseColor = shimmerBaseColor
        self.shimmerHighlightColor = shimmerHighlightColor
        self.separatorColor = separatorColor
        self.separatorHeight = separatorHeight
    }
}

/// ``CometChatSuggestionListStyle`` resolved against a theme.
package struct ResolvedSuggestionListStyle {
    /// Fill of the list's card.
    public let backgroundColor: Color
    /// The list's border.
    public let strokeColor: Color
    /// The list's border width; `0` removes the border.
    public let strokeWidth: CGFloat
    /// The list's corner radius.
    public let cornerRadius: CGFloat
    /// The list's height cap; it scrolls past it.
    public let maxHeight: CGFloat
    /// Fill of each row.
    public let itemBackgroundColor: Color
    /// A row's name.
    public let itemTextColor: Color
    /// Font of a row's name.
    public let itemTextStyle: Font
    /// A row's second line — the suggestion's `infoText`, when it has one.
    public let itemInfoTextColor: Color
    /// Font of a row's second line.
    public let itemInfoTextStyle: Font
    /// A row avatar's side.
    public let avatarSize: CGFloat
    /// Fill behind a row avatar's initials.
    public let avatarBackgroundColor: Color
    /// A row avatar's initials.
    public let avatarTextColor: Color
    /// Font of a row avatar's initials.
    public let avatarFont: Font
    /// The loading rows' placeholder shapes.
    public let shimmerBaseColor: Color
    /// The band that sweeps over the loading rows.
    public let shimmerHighlightColor: Color
    /// The line between rows.
    public let separatorColor: Color
    /// The thickness of the line between rows; `0` draws none.
    public let separatorHeight: CGFloat
    /// The card's shadow — v5's `applyCornerRadiusAndShadow` (SUG:84-89): black at 10 %,
    /// radius 10, offset (1, 1). Not style: Compose's list has no shadow property.
    public let shadowColor: Color
    public let shadowRadius: CGFloat
    public let shadowOffset: CGSize
    /// The dot on an online user's avatar — v5's suggestion view (SUG:24-30, 209-212): `success`
    /// in a ring of the card's background. Not style: Compose's list draws no status.
    public let statusIndicatorColor: Color
    /// The dot's ring — the card's `backgroundColor`, as v5's (SUG:28).
    public let statusIndicatorRingColor: Color

    /// Resolves `s` against `theme` in `colorScheme`: each `nil` property takes its default,
    /// and `avatarStyle` splits into the four `avatar…` fields.
    public init(_ s: CometChatSuggestionListStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        let t = theme.typography
        // v5's card (SUGS:13-15; SUG:55-89): background1, strokeLight 1, radius 16, 200 high at most.
        backgroundColor = s.backgroundColor ?? c.background1
        strokeColor = s.strokeColor ?? c.strokeLight
        strokeWidth = s.strokeWidth ?? 1
        cornerRadius = s.cornerRadius ?? 16
        maxHeight = s.maxHeight ?? 200
        // Items: transparent, textColorPrimary / heading4Medium, textColorSecondary / bodyRegular.
        itemBackgroundColor = s.itemBackgroundColor ?? .clear
        itemTextColor = s.itemTextColor ?? c.textPrimary
        itemTextStyle = s.itemTextStyle ?? t.heading4Medium
        itemInfoTextColor = s.itemInfoTextColor ?? c.textSecondary
        itemInfoTextStyle = s.itemInfoTextStyle ?? t.bodyRegular
        // The avatar at a fixed 40 (`CometChatSuggestionList.kt:278`), in v5's avatar style
        // (AvatarStyle.swift:13-26): initials `heading2Bold`, `white` on `extendedPrimary500`.
        let a = s.avatarStyle ?? AvatarStyle()
        avatarSize = a.size ?? 40
        avatarBackgroundColor = a.backgroundColor ?? c.avatarFallbackBackground
        avatarTextColor = a.textColor ?? c.avatarFallbackText
        avatarFont = a.font ?? t.heading2Bold
        // Shimmer: v5's sweep, background2 → background1 (D-80); no separators (SUG:78).
        shimmerBaseColor = s.shimmerBaseColor ?? c.background2
        shimmerHighlightColor = s.shimmerHighlightColor ?? c.background1
        separatorColor = s.separatorColor ?? c.strokeLight
        separatorHeight = s.separatorHeight ?? 0
        shadowColor = Color.black.opacity(0.1)
        shadowRadius = 10
        shadowOffset = CGSize(width: 1, height: 1)
        statusIndicatorColor = c.success
        statusIndicatorRingColor = backgroundColor
    }
}
