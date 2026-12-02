import SwiftUI
import CometChatCore

/// The Saved Messages screen's style (savedmessages/CometChatUI.md §3). Android has no style for
/// this component on either toolkit, so the vocabulary is Conversations' (SM-D12) and the defaults
/// are v5's `SavedMessagesStyle`, mapped to v6 tokens. Sparse — resolved at render, so two themes
/// render side by side. **Thirteen properties here and eight on ``itemStyle``, all live.**
public struct CometChatSavedMessagesStyle: Equatable, Sendable {
    // Screen
    /// Default `background1` (v5 `backgroundColor`).
    public var backgroundColor: Color?
    /// The bar's title — the fallback path only; on Liquid Glass the bar is the system's.
    public var titleColor: Color?
    /// The bar's title font — the fallback path only. Default `heading4Bold`.
    public var titleFont: Font?
    /// The back chevron. Default `chevron.backward`.
    public var backIcon: Image?
    /// Default `iconTintPrimary`.
    public var backIconTint: Color?
    // States
    /// The shimmer's bars. Default `background3`.
    public var loadingStateSurfaceColor: Color?
    /// Default v5's `bookmark` art.
    public var emptyStateIcon: Image?
    /// Default v5's `error-icon` art.
    public var errorStateIcon: Image?
    /// Title / subtitle font and colour and the icon tint of the empty state. The icon tint
    /// defaults to `neutral300`.
    public var emptyStateStyle: StateViewStyle?
    public var errorStateStyle: StateViewStyle?
    // The unsave affordance — the trailing swipe, the only one (§6.1 A13)
    /// Default v5's `bookmark-add` (SM-D17).
    public var unsaveOptionIcon: Image?
    /// v5's `unsaveActionBackgroundColor`, default `error`.
    public var unsaveActionBackgroundColor: Color?
    // The row
    public var itemStyle: SavedMessageListItemStyle?

    public init() {}
}

/// Resolved once per body (`s.x ?? theme.y`). Takes the render path and Reduce Transparency
/// because the bar's title styling depends on whether the bar is Liquid Glass — one gate,
/// ``GlassRendering/isMaterial(renderPath:reduceTransparency:)``.
package struct ResolvedSavedMessagesStyle {
    public let scaffold: ResolvedScaffoldStyle
    public let backgroundColor: Color
    public let titleColor: Color, titleFont: Font
    public let backIcon: Image?
    public let backIconTint: Color
    public let shimmerSurface: Color
    public let emptyIcon: Image, emptyIconTint: Color?
    public let errorIcon: Image, errorIconTint: Color?
    public let emptyState: ResolvedStateViewStyle
    public let errorState: ResolvedStateViewStyle
    public let unsaveIcon: Image
    public let unsaveActionBackgroundColor: Color
    public let item: ResolvedSavedMessageListItemStyle
    /// True on Liquid Glass: the bar is the system's, and the title styling steps aside.
    public let chromeBackgroundIsMaterial: Bool

    public init(_ s: CometChatSavedMessagesStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        chromeBackgroundIsMaterial = GlassRendering.isMaterial(renderPath: renderPath,
                                                               reduceTransparency: reduceTransparency)
        backgroundColor = s.backgroundColor ?? c.background1              // V5S :19
        titleColor = s.titleColor ?? c.textPrimary                        // V5S :31
        titleFont = s.titleFont ?? t.heading4Bold                         // V5S :34 (17 bold)
        backIcon = s.backIcon
        backIconTint = s.backIconTint ?? c.iconTintPrimary
        shimmerSurface = s.loadingStateSurfaceColor ?? c.background3
        let empty = s.emptyStateStyle ?? .init(), error = s.errorStateStyle ?? .init()
        emptyIcon = s.emptyStateIcon ?? Image(.bookmark)                  // V5SM :124
        emptyIconTint = empty.iconTint ?? c.neutral300                    // ListBase :312
        errorIcon = s.errorStateIcon ?? Image(.errorState)                // V5SM :122
        errorIconTint = error.iconTint                                    // original colours
        emptyState = ResolvedStateViewStyle(empty, theme: theme, colorScheme: colorScheme)
        errorState = ResolvedStateViewStyle(error, theme: theme, colorScheme: colorScheme)
        unsaveIcon = s.unsaveOptionIcon ?? Image(.bookmarkAdd)            // V5SM :376
        unsaveActionBackgroundColor = s.unsaveActionBackgroundColor ?? c.error   // V5S :132
        item = ResolvedSavedMessageListItemStyle(s.itemStyle ?? .init(), theme: theme, colorScheme: colorScheme)
        scaffold = ResolvedScaffoldStyle(
            backgroundColor: backgroundColor, titleColor: titleColor, titleFont: titleFont,
            toolbarSeparatorColor: c.strokeLight, showToolbarSeparator: false,
            searchBackgroundColor: c.background3, searchTextColor: c.textPrimary,
            searchPlaceholderColor: c.textTertiary, searchCornerRadius: theme.shapes.extraLarge,
            emptyState: emptyState, errorState: errorState,
            shimmer: ResolvedShimmerStyle(surface: shimmerSurface, avatarSize: item.avatarSize),
            chromeBackgroundIsMaterial: chromeBackgroundIsMaterial)
    }
}
