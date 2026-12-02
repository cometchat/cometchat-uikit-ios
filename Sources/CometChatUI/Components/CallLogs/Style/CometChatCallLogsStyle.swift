import SwiftUI

/// Sparse overrides for the call log, resolved at render. The properties are Compose's
/// `CometChatCallLogsStyle` (CS:66-120) that this screen can apply; the defaults they resolve
/// to are **iOS v5's** `CallLogStyle` (cited `V5CLS:` in the resolver).
///
/// Every property here is applied (ledger CA21). Not carried: Compose's toolbar title colour
/// and font, back icon and toolbar separator — the bar is the system's large-title bar, which
/// draws all four itself, and CA21 forbids carrying a property that styles nothing.
public struct CometChatCallLogsStyle: Equatable, Sendable {
    // Container
    public var backgroundColor: Color?
    public var strokeColor: Color?
    public var strokeWidth: CGFloat?
    public var cornerRadius: CGFloat?

    /// The navigation bar's fill. v5 paints this screen's bar in the list's background
    /// (V5CLS:62); left unset, it does the same **unless the bar is Liquid Glass**, when the
    /// system's material is kept (the Groups rule). Set it to paint the bar on every path.
    public var navigationBarBackgroundColor: Color?
    /// The bar buttons' tint — the back button and the overflow item. v5's
    /// `navigationBarItemsTintColor`.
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

    // Retry
    public var retryButtonTextColor: Color?
    public var retryButtonTextFont: Font?
    public var retryButtonBackgroundColor: Color?
    public var retryButtonStrokeColor: Color?
    public var retryButtonStrokeWidth: CGFloat?
    public var retryButtonCornerRadius: CGFloat?

    public var itemStyle: CallLogListItemStyle?

    public init() {}
    public init(backgroundColor: Color? = nil, itemStyle: CallLogListItemStyle? = nil) {
        self.backgroundColor = backgroundColor; self.itemStyle = itemStyle
    }
}

// MARK: - Resolution

/// Resolved once per body — the Groups resolver's shape. It takes the render path and Reduce
/// Transparency because one value — the navigation bar's fill — depends on whether the bar is
/// Liquid Glass, and that question has exactly one place to be asked.
///
/// The state views are v5's `StateView`, the one the groups and members lists already draw
/// (`GroupsStateView`), so their resolved styles are that view's.
package struct ResolvedCallLogsStyle {
    public let scaffold: ResolvedScaffoldStyle
    public let backgroundColor: Color
    public let strokeColor: Color, strokeWidth: CGFloat, cornerRadius: CGFloat
    /// `nil` leaves the bar to the system — its material on iOS 26.
    public let navigationBarBackgroundColor: Color?
    public let navigationBarItemsTintColor: Color
    public let item: ResolvedCallLogListItemStyle
    public let emptyState: ResolvedGroupsStateStyle
    public let errorState: ResolvedGroupsStateStyle
    public let retry: ResolvedGroupsRetryStyle
    public let shimmerSurface: Color
    /// The band that sweeps over ``shimmerSurface`` — v5's `colorGradient2`.
    package let shimmerHighlight: Color
    public let chromeBackgroundIsMaterial: Bool

    /// - Parameter reduceTransparency: defaulted, as on the groups resolver; a view feeds it
    ///   from `@Environment(\.accessibilityReduceTransparency)`.
    public init(_ s: CometChatCallLogsStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1                 // V5CLS:46
        strokeColor = s.strokeColor ?? .clear
        strokeWidth = s.strokeWidth ?? 0                                     // V5CLS:48
        cornerRadius = s.cornerRadius ?? 0                                   // V5CLS:52

        // The one gate. v5 paints the bar; on Liquid Glass the Kit tints a system surface
        // but never repaints it, so the default steps aside there (groups plan D2).
        chromeBackgroundIsMaterial = GlassRendering.isMaterial(
            renderPath: renderPath, reduceTransparency: reduceTransparency)
        navigationBarBackgroundColor = s.navigationBarBackgroundColor
            ?? (chromeBackgroundIsMaterial ? nil : backgroundColor)          // V5CLS:62
        navigationBarItemsTintColor = s.navigationBarItemsTintColor ?? c.iconTintPrimary  // V5CLS:64

        item = ResolvedCallLogListItemStyle(s.itemStyle ?? .init(), theme: theme, colorScheme: colorScheme)

        let empty = s.emptyStateStyle ?? .init(), error = s.errorStateStyle ?? .init()
        emptyState = ResolvedGroupsStateStyle(
            titleColor: s.emptyStateTitleColor ?? empty.titleColor ?? c.textPrimary,          // V5CLS:88
            titleFont: s.emptyStateTitleFont ?? empty.titleFont ?? t.heading4Bold,            // V5CLS:86
            subtitleColor: s.emptyStateSubtitleColor ?? empty.subtitleColor ?? c.textSecondary,  // V5CLS:92
            subtitleFont: s.emptyStateSubtitleFont ?? empty.subtitleFont ?? t.bodyRegular,    // V5CLS:90
            // v5's empty image is an SF Symbol, tinted (V5CL:113).
            icon: s.emptyStateIcon ?? Image(systemName: "phone.fill"),
            iconTint: s.emptyStateIcon == nil ? (empty.iconTint ?? c.neutral300) : empty.iconTint)
        errorState = ResolvedGroupsStateStyle(
            titleColor: s.errorStateTitleColor ?? error.titleColor ?? c.textPrimary,          // V5CLS:68
            titleFont: s.errorStateTitleFont ?? error.titleFont ?? t.heading4Bold,            // V5CLS:66
            subtitleColor: s.errorStateSubtitleColor ?? error.subtitleColor ?? c.textSecondary,  // V5CLS:72
            subtitleFont: s.errorStateSubtitleFont ?? error.subtitleFont ?? t.bodyRegular,    // V5CLS:70
            // v5's error image is its own art, in its own colours (V5CL:112).
            icon: s.errorStateIcon ?? Image(.errorState),
            iconTint: error.iconTint)
        retry = ResolvedGroupsRetryStyle(
            textColor: s.retryButtonTextColor ?? c.white,                                     // V5CLS:74
            textFont: s.retryButtonTextFont ?? t.buttonMedium,                                // V5CLS:76
            backgroundColor: s.retryButtonBackgroundColor ?? c.primary,                       // V5CLS:78
            strokeColor: s.retryButtonStrokeColor ?? .clear,                                  // V5CLS:80
            strokeWidth: s.retryButtonStrokeWidth ?? 0,                                       // V5CLS:82
            // v5's is 0 (V5CLS:84); 8, as on the groups list (gaps.md CX10).
            cornerRadius: s.retryButtonCornerRadius ?? 8)
        // v5's `CometChatShimmerView`: a `backgroundColor04` base with a `backgroundColor03` band
        // sweeping across every 0.9 s (`CometChatShimmer.swift`:13-14, 24-30).
        shimmerSurface = s.loadingStateSurfaceColor ?? c.background4
        shimmerHighlight = c.background3

        // The scaffold's slice. Its own state views are never drawn — the component passes
        // v5's — so the two state styles here are the theme's defaults.
        scaffold = ResolvedScaffoldStyle(
            backgroundColor: backgroundColor,
            titleColor: c.textPrimary, titleFont: t.heading2Bold,
            toolbarSeparatorColor: c.strokeLight, showToolbarSeparator: false,
            searchBackgroundColor: c.background3, searchTextColor: c.textPrimary,
            searchPlaceholderColor: c.textTertiary, searchCornerRadius: theme.shapes.extraLarge,
            emptyState: ResolvedStateViewStyle(empty, theme: theme, colorScheme: colorScheme),
            errorState: ResolvedStateViewStyle(error, theme: theme, colorScheme: colorScheme),
            shimmer: ResolvedShimmerStyle(surface: shimmerSurface, avatarSize: item.avatarSize),
            chromeBackgroundIsMaterial: chromeBackgroundIsMaterial)
    }
}
