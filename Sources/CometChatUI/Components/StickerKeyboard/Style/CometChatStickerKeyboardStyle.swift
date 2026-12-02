import SwiftUI

// Sparse overrides resolved at render (plan §6.3): every property Optional, so a
// style carries only deliberate changes and the theme flows through the rest.
//
// Compose's properties under Compose's names (`CometChatStickerKeyboardStyle.kt:30-41`),
// every one applied, less `tabActiveIndicatorColor`: v5 marks no selected tab, so there is no
// bar to colour (appearance spec 18.4, §5). Defaults are v5's look (appearance spec §4.18):
// the two sizes (stickerkeyboard.md §5.1) and the empty title's `heading4Medium`
// (v5 `StickerKeyboardStyle.swift:14-15`).

/// The sticker keyboard's appearance — Compose's `CometChatStickerKeyboardStyle`.
public struct CometChatStickerKeyboardStyle: Equatable, Sendable {
    /// The keyboard's background. Default `background1`.
    public var backgroundColor: Color?
    /// The line above the tab bar. Default `strokeDefault`.
    public var separatorColor: Color?
    /// A tab's icon. Default 32 — v5's icon (Compose's is 36).
    public var tabIconSize: CGFloat?
    /// A sticker cell's side. `nil` — the default — is v5's cell, a quarter of the
    /// grid less three 16 pt gaps; a value fixes the size, capped at the column's
    /// width as Compose's `size` is by the grid's cell.
    public var stickerItemSize: CGFloat?
    /// The empty state's title colour. Default `textPrimary`.
    public var emptyStateTitleTextColor: Color?
    /// The empty state's title font. Default `heading4Medium` — v5's (appearance spec 18.9).
    public var emptyStateTitleTextStyle: Font?
    /// The empty state's subtitle colour. Default `textSecondary`.
    public var emptyStateSubtitleTextColor: Color?
    /// The empty state's subtitle font. Default `bodyRegular`.
    public var emptyStateSubtitleTextStyle: Font?
    /// The error message's colour. Default `textSecondary`.
    public var errorStateTextColor: Color?
    /// The error message's font, and the Retry label's. Default `bodyRegular`.
    public var errorStateTextStyle: Font?

    /// Creates a style; every `nil` property takes its default.
    public init(
        backgroundColor: Color? = nil,
        separatorColor: Color? = nil,
        tabIconSize: CGFloat? = nil,
        stickerItemSize: CGFloat? = nil,
        emptyStateTitleTextColor: Color? = nil,
        emptyStateTitleTextStyle: Font? = nil,
        emptyStateSubtitleTextColor: Color? = nil,
        emptyStateSubtitleTextStyle: Font? = nil,
        errorStateTextColor: Color? = nil,
        errorStateTextStyle: Font? = nil
    ) {
        self.backgroundColor = backgroundColor
        self.separatorColor = separatorColor
        self.tabIconSize = tabIconSize
        self.stickerItemSize = stickerItemSize
        self.emptyStateTitleTextColor = emptyStateTitleTextColor
        self.emptyStateTitleTextStyle = emptyStateTitleTextStyle
        self.emptyStateSubtitleTextColor = emptyStateSubtitleTextColor
        self.emptyStateSubtitleTextStyle = emptyStateSubtitleTextStyle
        self.errorStateTextColor = errorStateTextColor
        self.errorStateTextStyle = errorStateTextStyle
    }
}

// MARK: - Resolution

/// ``CometChatStickerKeyboardStyle`` with the theme applied — computed once per
/// `body`.
package struct ResolvedStickerKeyboardStyle {
    /// The keyboard's background.
    public let backgroundColor: Color
    /// The line above the tab bar.
    public let separatorColor: Color
    /// A tab's icon side.
    public let tabIconSize: CGFloat
    /// `nil` keeps v5's width-derived cell.
    public let stickerItemSize: CGFloat?
    /// The empty state's title colour.
    public let emptyStateTitleTextColor: Color
    /// The empty state's title font.
    public let emptyStateTitleTextStyle: Font
    /// The empty state's subtitle colour.
    public let emptyStateSubtitleTextColor: Color
    /// The empty state's subtitle font.
    public let emptyStateSubtitleTextStyle: Font
    /// The error message's colour.
    public let errorStateTextColor: Color
    /// The error message's font, and the Retry label's.
    public let errorStateTextStyle: Font

    // Not style properties: the theme tokens and images the keyboard reads directly.
    /// The Retry label — Compose's button is `primary` (SKC:358).
    public let retryColor: Color
    /// The shimmer's base — v5's `backgroundColor04` (`CometChatShimmer.swift:13`; spec 18.5).
    public let shimmerColor: Color
    /// The band that sweeps over ``shimmerColor`` — v5's `backgroundColor03`
    /// (`CometChatShimmer.swift:14`; spec 18.5).
    public let shimmerHighlightColor: Color
    /// A failed tab icon's placeholder — `backgroundColor3` (`StickerTabBar.kt:154`).
    public let failedTabIconColor: Color
    /// A sticker that failed to load — v5's `default-sticker-image`, in its own colours
    /// (`CometChatStickerKeyboardItem.swift:84-97`; spec 18.7).
    public let failedStickerImage: Image
    /// The empty state's icon — v5's `sticker-image-filled`, drawn 60 × 60
    /// (V5K:88-94; spec 18.8).
    public let emptyStateIcon: Image
    /// The empty state's icon tint — v5's `iconColorTertiary` (V5K:92).
    public let emptyStateIconTint: Color

    /// Resolves `s` against `theme`'s colours for `colorScheme`: each `nil`
    /// property takes its theme default.
    public init(_ s: CometChatStickerKeyboardStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1
        separatorColor = s.separatorColor ?? c.strokeDefault
        tabIconSize = s.tabIconSize ?? StickerKeyboardMetrics.tabIconSize
        stickerItemSize = s.stickerItemSize
        emptyStateTitleTextColor = s.emptyStateTitleTextColor ?? c.textPrimary
        emptyStateTitleTextStyle = s.emptyStateTitleTextStyle ?? t.heading4Medium
        emptyStateSubtitleTextColor = s.emptyStateSubtitleTextColor ?? c.textSecondary
        emptyStateSubtitleTextStyle = s.emptyStateSubtitleTextStyle ?? t.bodyRegular
        errorStateTextColor = s.errorStateTextColor ?? c.textSecondary
        errorStateTextStyle = s.errorStateTextStyle ?? t.bodyRegular
        retryColor = c.primary
        shimmerColor = c.background4
        shimmerHighlightColor = c.background3
        failedTabIconColor = c.background3
        failedStickerImage = Image(.stickerPlaceholder)
        emptyStateIcon = Image(.stickerFilled)
        emptyStateIconTint = c.iconTintTertiary
    }
}

// MARK: - Metrics

/// v5's keyboard geometry (`CometChatStickerKeyboard.swift`, `origin/master-v5`).
/// The theme has no spacing tokens, so these are literals named after v5's.
public enum StickerKeyboardMetrics {
    /// The tab bar's height (V5K:223).
    public static let tabBarHeight: CGFloat = 49
    /// The tab bar's leading inset (V5K:28).
    public static let tabBarLeadingInset: CGFloat = 20
    /// Between two tab icons — v5's line spacing, `s5` (V5K:556).
    public static let tabSpacing: CGFloat = 20
    /// v5's tab icon (V5K:549).
    public static let tabIconSize: CGFloat = 32
    /// Between the separator and the tab bar, `s2` (V5K:228).
    public static let separatorToTabBar: CGFloat = 8
    /// The separator's thickness.
    public static let separatorHeight: CGFloat = 1
    /// Grid columns (V5K:543).
    public static let columns = 4
    /// Between two cells in a row, `s4` (V5K:542).
    public static let cellSpacing: CGFloat = 16
    /// Between two rows, `s5` (V5K:556).
    public static let rowSpacing: CGFloat = 20
    /// The grid's side insets, `p4` (V5K:231-232).
    public static let gridSideInset: CGFloat = 16
    /// The grid's top inset (V5K:42).
    public static let gridTopInset: CGFloat = 20
    /// A cell's and a tab icon's corner radius, `r2` (v5 `CometChatStickerKeyboardItem.swift:58-59`).
    public static let cornerRadius: CGFloat = 8
    /// The empty state's icon (V5K:90).
    public static let emptyIconSize: CGFloat = 60
    /// One pass of the loading shimmer, in seconds — v5's (`CometChatShimmer.swift:26-30`).
    public static let shimmerDuration: Double = 0.9

    /// v5's grid height: 210 on a phone up to 667 pt long, 250 otherwise
    /// (V5K:236-240; `DeviceTypeConstants.swift:14-20`).
    public static func gridHeight(screenLength: CGFloat) -> CGFloat {
        screenLength <= 667 ? 210 : 250
    }

    /// v5's whole keyboard: the grid, the separator, its gap and the tab bar —
    /// 268 or 308.
    public static func height(screenLength: CGFloat) -> CGFloat {
        gridHeight(screenLength: screenLength) + separatorHeight + separatorToTabBar + tabBarHeight
    }

    /// v5's cell side for a grid `width` wide, insets excluded: `(width − 3 × 16) / 4`
    /// (V5K:541-547).
    public static func cellSize(gridWidth width: CGFloat) -> CGFloat {
        max(0, (width - CGFloat(columns - 1) * cellSpacing) / CGFloat(columns))
    }
}
