import SwiftUI

/// Sparse overrides for the users list, resolved at render. The properties are Compose's
/// `CometChatUsersStyle` (CS:22–98); the defaults they resolve to are **iOS v5's** `UsersStyle`
/// (cited as `V5S:` in the resolver).
public struct CometChatUsersStyle: Equatable, Sendable {
    // Container — Compose's card stroke and corner. Nothing by default, as on v5.
    public var backgroundColor: Color?
    public var strokeColor: Color?
    public var strokeWidth: CGFloat?
    public var cornerRadius: CGFloat?

    // Toolbar. The bar is the system's, so the title's colour and font are the system's too;
    // these are accepted so Compose's surface is whole, as on the groups list.
    public var titleColor: Color?
    public var titleFont: Font?
    public var backIcon: Image?
    public var backIconTint: Color?
    public var toolbarSeparatorColor: Color?
    public var toolbarSeparatorHeight: CGFloat?
    public var showToolbarSeparator: Bool?

    /// The navigation bar's fill. v5 paints this screen's bar in the list's background
    /// (V5S:79); left unset, it does the same **unless the bar is Liquid Glass**, when the
    /// system's material is kept. Set it to paint the bar on every path.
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
    /// Compose's `emptyStateStyle` / `errorStateStyle`: a second way to say the properties
    /// above. The flat ones win when both are set.
    public var emptyStateStyle: StateViewStyle?
    public var errorStateStyle: StateViewStyle?
    /// Compose's `loadingStateStyle` — the shimmer's surface colour.
    public var loadingStateSurfaceColor: Color?

    // Retry — Compose has none on this style; the Kotlin View's `cometchatUsersRetryButton*`
    // attributes (KX:65–70) and v5's `retryButton*` (V5S:96–112).
    public var retryButtonTextColor: Color?
    public var retryButtonTextFont: Font?
    public var retryButtonBackgroundColor: Color?
    public var retryButtonStrokeColor: Color?
    public var retryButtonStrokeWidth: CGFloat?
    public var retryButtonCornerRadius: CGFloat?

    // Search. The field is the navigation bar's and the system styles it; accepted and
    // documented, as on the groups list.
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

    // Sticky letter headers (CS:150–152).
    public var stickyHeaderTextColor: Color?
    public var stickyHeaderFont: Font?
    public var stickyHeaderBackgroundColor: Color?

    // Selection toolbar — toolbar items, which the system places and draws.
    public var discardSelectionIcon: Image?
    public var discardSelectionIconTint: Color?
    public var submitSelectionIcon: Image?
    public var submitSelectionIconTint: Color?
    public var selectionCountTextColor: Color?
    public var selectionCountTextFont: Font?

    /// Compose's `popupMenuStyle`. The menu is a system context menu; this styles nothing.
    public var popupMenuStyle: PopupMenuStyle?

    public var itemStyle: UserListItemStyle?

    public init() {}
    public init(titleColor: Color? = nil, itemStyle: UserListItemStyle? = nil) {
        self.titleColor = titleColor; self.itemStyle = itemStyle
    }
}

// MARK: - Resolution

/// Resolved once per body. Takes the render path and Reduce Transparency because one value
/// here — the navigation bar's fill — depends on whether the bar is Liquid Glass, and that
/// question has exactly one place to be asked: `GlassRendering.isMaterial`.
package struct ResolvedUsersStyle {
    public let scaffold: ResolvedScaffoldStyle
    public let backgroundColor: Color
    public let strokeColor: Color, strokeWidth: CGFloat, cornerRadius: CGFloat
    /// `nil` leaves the bar to the system — its material on iOS 26.
    public let navigationBarBackgroundColor: Color?
    public let navigationBarItemsTintColor: Color
    /// The back icon's own tint, else the bar items' — the UIKit toolkit's rule.
    public let backIconTint: Color
    public let stickyHeaderTextColor: Color
    public let stickyHeaderFont: Font
    public let stickyHeaderBackgroundColor: Color
    public let item: ResolvedUserListItemStyle
    public let emptyState: ResolvedGroupsStateStyle
    public let errorState: ResolvedGroupsStateStyle
    public let retry: ResolvedGroupsRetryStyle
    public let shimmerSurface: Color
    public let chromeBackgroundIsMaterial: Bool

    /// - Parameter reduceTransparency: defaulted, as on the groups resolver; a view feeds it
    ///   from `@Environment(\.accessibilityReduceTransparency)`.
    public init(_ s: CometChatUsersStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1                 // V5S:55
        strokeColor = s.strokeColor ?? .clear                                // V5S:61
        strokeWidth = s.strokeWidth ?? 0                                     // V5S:58
        cornerRadius = s.cornerRadius ?? 0                                   // V5S:64

        // The one gate. v5 paints the bar; on Liquid Glass the Kit tints a system surface but
        // never repaints it, so the default steps aside there (groups plan D2).
        chromeBackgroundIsMaterial = GlassRendering.isMaterial(
            renderPath: renderPath, reduceTransparency: reduceTransparency)
        navigationBarBackgroundColor = s.navigationBarBackgroundColor
            ?? (chromeBackgroundIsMaterial ? nil : backgroundColor)          // V5S:79
        navigationBarItemsTintColor = s.navigationBarItemsTintColor ?? c.iconTintHighlight  // V5S:82
        backIconTint = s.backIconTint ?? navigationBarItemsTintColor

        stickyHeaderTextColor = s.stickyHeaderTextColor ?? c.textHighlight   // V5S:167
        stickyHeaderFont = s.stickyHeaderFont ?? t.heading4Medium            // V5S:170
        // The letter alone, as the system's own index lists draw it (Contacts): no band, pinned,
        // with the rows passing beneath it. A fill is the integrator's to ask for.
        stickyHeaderBackgroundColor = s.stickyHeaderBackgroundColor ?? .clear

        item = ResolvedUserListItemStyle(s.itemStyle ?? .init(), theme: theme,
                                         colorScheme: colorScheme, listBackground: backgroundColor)

        let empty = s.emptyStateStyle ?? .init(), error = s.errorStateStyle ?? .init()
        emptyState = ResolvedGroupsStateStyle(
            titleColor: s.emptyStateTitleColor ?? empty.titleColor ?? c.textPrimary,          // V5S:118
            titleFont: s.emptyStateTitleFont ?? empty.titleFont ?? t.heading3Bold,            // V5S:115
            subtitleColor: s.emptyStateSubtitleColor ?? empty.subtitleColor ?? c.textSecondary,  // V5S:124
            subtitleFont: s.emptyStateSubtitleFont ?? empty.subtitleFont ?? t.bodyRegular,    // V5S:121
            // v5's empty image is an SF Symbol, tinted (V5:202; V5LB:312).
            icon: s.emptyStateIcon ?? Image(systemName: "person.fill"),
            iconTint: s.emptyStateIcon == nil ? (empty.iconTint ?? c.neutral300) : empty.iconTint)
        errorState = ResolvedGroupsStateStyle(
            titleColor: s.errorStateTitleColor ?? error.titleColor ?? c.textPrimary,          // V5S:88
            titleFont: s.errorStateTitleFont ?? error.titleFont ?? t.heading3Bold,            // V5S:85
            subtitleColor: s.errorStateSubtitleColor ?? error.subtitleColor ?? c.textSecondary,  // V5S:94
            subtitleFont: s.errorStateSubtitleFont ?? error.subtitleFont ?? t.bodyRegular,    // V5S:91
            // v5's error image is its own art, in its own colours (V5:198).
            icon: s.errorStateIcon ?? Image(.errorState),
            iconTint: error.iconTint)
        retry = ResolvedGroupsRetryStyle(
            textColor: s.retryButtonTextColor ?? c.primaryButtonText,                         // V5S:97
            textFont: s.retryButtonTextFont ?? t.buttonMedium,                                // V5S:100
            backgroundColor: s.retryButtonBackgroundColor ?? c.primaryButtonBackground,       // V5S:103
            strokeColor: s.retryButtonStrokeColor ?? .clear,                                  // V5S:106
            strokeWidth: s.retryButtonStrokeWidth ?? 0,                                       // V5S:109
            cornerRadius: s.retryButtonCornerRadius ?? 8)                                     // V5S:112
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
