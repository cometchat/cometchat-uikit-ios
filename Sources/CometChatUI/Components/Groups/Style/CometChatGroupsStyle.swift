import SwiftUI

/// Sparse overrides for the groups list, resolved at render. The properties are Compose's
/// `CometChatGroupsStyle`; the defaults they resolve to are **iOS v5's** `GroupsStyle`
/// (cited as `V5S:` in the resolver).
///
/// Not carried: Compose's five `selectedGroups*` properties, which nothing on Android reads
/// (groups ledger N1).
public struct CometChatGroupsStyle: Equatable, Sendable {
    // Container
    public var backgroundColor: Color?
    public var strokeColor: Color?
    public var strokeWidth: CGFloat?
    public var cornerRadius: CGFloat?

    // Toolbar. The bar is the system's, so the title's colour and font are the system's too;
    // these are accepted so Compose's surface is whole and documented as having no effect,
    // like the conversations list's.
    public var titleColor: Color?
    public var titleFont: Font?
    public var backIcon: Image?
    public var backIconTint: Color?
    public var toolbarSeparatorColor: Color?
    public var toolbarSeparatorHeight: CGFloat?
    public var showToolbarSeparator: Bool?

    /// The navigation bar's fill. v5 paints this screen's bar in the list's background
    /// (V5S:77); left unset, it does the same **unless the bar is Liquid Glass**, when the
    /// system's material is kept (groups plan D2). Set it to paint the bar on every path.
    public var navigationBarBackgroundColor: Color?
    /// The bar buttons' tint — back, discard, submit. v5's `navigationBarItemsTintColor`.
    public var navigationBarItemsTintColor: Color?

    // State views
    public var emptyStateTitleColor: Color?
    public var emptyStateTitleFont: Font?
    public var emptyStateSubtitleColor: Color?
    public var emptyStateSubtitleFont: Font?
    public var emptyStateIcon: Image?
    public var errorStateTitleColor: Color?
    public var errorStateTitleFont: Font?
    public var errorStateSubtitleColor: Color?
    public var errorStateSubtitleFont: Font?
    public var errorStateIcon: Image?
    /// Compose's `emptyStateStyle` / `errorStateStyle`: a second way to say the eight
    /// properties above. The flat ones win when both are set.
    public var emptyStateStyle: StateViewStyle?
    public var errorStateStyle: StateViewStyle?
    /// Compose's `loadingStateStyle` — the shimmer's surface colour.
    public var loadingStateSurfaceColor: Color?

    // Retry
    public var retryButtonTextColor: Color?
    public var retryButtonTextFont: Font?
    public var retryButtonBackgroundColor: Color?
    public var retryButtonStrokeColor: Color?
    public var retryButtonStrokeWidth: CGFloat?
    public var retryButtonCornerRadius: CGFloat?

    // Search. The field is the navigation bar's and the system styles it; accepted and
    // documented, as on the conversations list.
    public var searchBackgroundColor: Color?
    public var searchTextColor: Color?
    public var searchTextFont: Font?
    public var searchPlaceholderColor: Color?
    public var searchPlaceholderFont: Font?
    public var searchStartIcon: Image?
    public var searchStartIconTint: Color?
    public var searchEndIcon: Image?
    public var searchEndIconTint: Color?
    public var searchCornerRadius: CGFloat?
    public var searchStrokeWidth: CGFloat?
    public var searchStrokeColor: Color?

    // Selection toolbar — toolbar items, which the system places and draws.
    public var discardSelectionIcon: Image?
    public var discardSelectionIconTint: Color?
    public var submitSelectionIcon: Image?
    public var submitSelectionIconTint: Color?
    public var selectionCountTextColor: Color?
    public var selectionCountTextFont: Font?

    /// Compose's `popupMenuStyle`. The menu is a system context menu; this styles nothing.
    public var popupMenuStyle: PopupMenuStyle?

    public var itemStyle: GroupListItemStyle?

    public init() {}
    public init(backgroundColor: Color? = nil, itemStyle: GroupListItemStyle? = nil) {
        self.backgroundColor = backgroundColor; self.itemStyle = itemStyle
    }
}

// MARK: - Resolution

/// One state view's resolved look — v5's `StateView`.
package struct ResolvedGroupsStateStyle {
    public let titleColor: Color, titleFont: Font
    public let subtitleColor: Color, subtitleFont: Font
    public let icon: Image
    /// `nil` draws the image in its own colours.
    public let iconTint: Color?
}

package struct ResolvedGroupsRetryStyle {
    public let textColor: Color, textFont: Font
    public let backgroundColor: Color
    public let strokeColor: Color, strokeWidth: CGFloat
    public let cornerRadius: CGFloat
}

/// Resolved once per body. Takes the render path and Reduce Transparency because one value
/// here — the navigation bar's fill — depends on whether the bar is Liquid Glass, and that
/// question has exactly one place to be asked.
package struct ResolvedGroupsStyle {
    public let scaffold: ResolvedScaffoldStyle
    public let backgroundColor: Color
    public let strokeColor: Color, strokeWidth: CGFloat, cornerRadius: CGFloat
    /// `nil` leaves the bar to the system — its material on iOS 26.
    public let navigationBarBackgroundColor: Color?
    public let navigationBarItemsTintColor: Color
    public let item: ResolvedGroupListItemStyle
    public let emptyState: ResolvedGroupsStateStyle
    public let errorState: ResolvedGroupsStateStyle
    public let retry: ResolvedGroupsRetryStyle
    public let shimmerSurface: Color
    public let chromeBackgroundIsMaterial: Bool

    /// - Parameter reduceTransparency: defaulted, as on the conversations resolver; a view
    ///   feeds it from `@Environment(\.accessibilityReduceTransparency)`.
    public init(_ s: CometChatGroupsStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1                 // V5S:53
        strokeColor = s.strokeColor ?? .clear                                // V5S:59
        strokeWidth = s.strokeWidth ?? 0                                     // V5S:56
        cornerRadius = s.cornerRadius ?? 0                                   // V5S:62

        // The one gate. v5 paints the bar; on Liquid Glass the Kit tints a system surface
        // but never repaints it, so the default steps aside there (plan D2, glass.md §2).
        chromeBackgroundIsMaterial = GlassRendering.isMaterial(
            renderPath: renderPath, reduceTransparency: reduceTransparency)
        navigationBarBackgroundColor = s.navigationBarBackgroundColor
            ?? (chromeBackgroundIsMaterial ? nil : backgroundColor)          // V5S:77
        navigationBarItemsTintColor = s.navigationBarItemsTintColor ?? c.iconTintHighlight  // V5S:80

        item = ResolvedGroupListItemStyle(s.itemStyle ?? .init(), theme: theme,
                                          colorScheme: colorScheme, listBackground: backgroundColor)

        let empty = s.emptyStateStyle ?? .init(), error = s.errorStateStyle ?? .init()
        emptyState = ResolvedGroupsStateStyle(
            titleColor: s.emptyStateTitleColor ?? empty.titleColor ?? c.textPrimary,          // V5S:116
            titleFont: s.emptyStateTitleFont ?? empty.titleFont ?? t.heading3Bold,            // V5S:113
            subtitleColor: s.emptyStateSubtitleColor ?? empty.subtitleColor ?? c.textSecondary,  // V5S:122
            subtitleFont: s.emptyStateSubtitleFont ?? empty.subtitleFont ?? t.bodyRegular,    // V5S:119
            // v5's empty image is an SF Symbol, tinted (v5 `CometChatGroups.swift`:361).
            icon: s.emptyStateIcon ?? Image(systemName: "person.2.fill"),
            iconTint: s.emptyStateIcon == nil ? (empty.iconTint ?? c.neutral300) : empty.iconTint)
        errorState = ResolvedGroupsStateStyle(
            titleColor: s.errorStateTitleColor ?? error.titleColor ?? c.textPrimary,          // V5S:86
            titleFont: s.errorStateTitleFont ?? error.titleFont ?? t.heading3Bold,            // V5S:83
            subtitleColor: s.errorStateSubtitleColor ?? error.subtitleColor ?? c.textSecondary,  // V5S:92
            subtitleFont: s.errorStateSubtitleFont ?? error.subtitleFont ?? t.bodyRegular,    // V5S:89
            // v5's error image is its own art, in its own colours (:357).
            icon: s.errorStateIcon ?? Image(.errorState),
            iconTint: error.iconTint)
        retry = ResolvedGroupsRetryStyle(
            textColor: s.retryButtonTextColor ?? c.primaryButtonText,                         // V5S:95
            textFont: s.retryButtonTextFont ?? t.buttonMedium,                                // V5S:98
            backgroundColor: s.retryButtonBackgroundColor ?? c.primaryButtonBackground,       // V5S:101
            strokeColor: s.retryButtonStrokeColor ?? .clear,                                  // V5S:104
            strokeWidth: s.retryButtonStrokeWidth ?? 0,                                       // V5S:107
            cornerRadius: s.retryButtonCornerRadius ?? 8)                                     // V5S:110
        shimmerSurface = s.loadingStateSurfaceColor ?? c.background3

        // The scaffold's slice. Its own state views are never drawn — the component passes
        // v5's — so the two state styles here are the theme's defaults.
        scaffold = ResolvedScaffoldStyle(
            backgroundColor: backgroundColor,
            titleColor: s.titleColor ?? c.textPrimary, titleFont: s.titleFont ?? t.heading2Bold,
            toolbarSeparatorColor: s.toolbarSeparatorColor ?? c.strokeLight,
            showToolbarSeparator: s.showToolbarSeparator ?? false,
            searchBackgroundColor: s.searchBackgroundColor ?? c.background3,
            searchTextColor: s.searchTextColor ?? c.textPrimary,
            searchPlaceholderColor: s.searchPlaceholderColor ?? c.textTertiary,
            searchCornerRadius: s.searchCornerRadius ?? theme.shapes.extraLarge,
            emptyState: ResolvedStateViewStyle(empty, theme: theme, colorScheme: colorScheme),
            errorState: ResolvedStateViewStyle(error, theme: theme, colorScheme: colorScheme),
            shimmer: ResolvedShimmerStyle(surface: shimmerSurface, avatarSize: item.avatarSize),
            chromeBackgroundIsMaterial: chromeBackgroundIsMaterial,
            // The selection bar's tokens — declared on the style since the Compose port, and
            // until now read by nothing.
            selectionBar: ResolvedSelectionBarStyle(
                discardIcon: s.discardSelectionIcon, discardIconTint: s.discardSelectionIconTint,
                submitIcon: s.submitSelectionIcon, submitIconTint: s.submitSelectionIconTint,
                countTextColor: s.selectionCountTextColor, countTextFont: s.selectionCountTextFont,
                theme: theme, colorScheme: colorScheme))
    }
}
