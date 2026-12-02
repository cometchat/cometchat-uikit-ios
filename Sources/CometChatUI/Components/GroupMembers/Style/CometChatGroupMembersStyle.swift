import SwiftUI

/// Sparse overrides for the group-members list, resolved at render. The properties are
/// Compose's `CometChatGroupMembersStyle` — all fifty-four, flat as Compose has them, under
/// the spellings the Kit's other styles use (`…Color` for `…TextColor`, `…Font` for
/// `…TextStyle`). The defaults they resolve to are **iOS v5's** (cited `V5:`, `V5S:`,
/// `V5LI:` in the resolver).
public struct CometChatGroupMembersStyle: Equatable, Sendable {
    // Container
    public var backgroundColor: Color?
    public var cornerRadius: CGFloat?
    public var strokeColor: Color?
    public var strokeWidth: CGFloat?

    // Toolbar. The bar is the system's, so the title's colour and font are the system's too;
    // accepted so Compose's surface is whole, and documented as having no effect.
    public var titleColor: Color?
    public var titleFont: Font?
    public var backIcon: Image?
    public var backIconTint: Color?

    // Search. The field is the navigation bar's and the system styles it; accepted and
    // documented, as on the groups list.
    public var searchBackgroundColor: Color?
    public var searchTextColor: Color?
    public var searchTextFont: Font?
    public var searchPlaceholderColor: Color?
    public var searchStartIcon: Image?
    public var searchStartIconTint: Color?
    public var searchEndIcon: Image?
    public var searchEndIconTint: Color?
    public var searchCornerRadius: CGFloat?
    public var searchStrokeWidth: CGFloat?
    public var searchStrokeColor: Color?

    // Row
    public var itemBackgroundColor: Color?
    /// The selected row's fill. Unset by default: v5 declares the colour and never draws it
    /// (V5S:24), so a selected row looks like any other but for its checkbox (plan D9).
    public var itemSelectedBackgroundColor: Color?
    public var itemTitleColor: Color?
    public var itemTitleFont: Font?
    /// The chip's text for an admin and a moderator. Compose's `itemScopeTextColor`; when
    /// unset, `scopeChipTextColor` decides.
    public var itemScopeTextColor: Color?
    public var itemScopeTextFont: Font?

    // The scope chip
    public var scopeChipOwnerBackgroundColor: Color?
    public var scopeChipOwnerTextColor: Color?
    public var scopeChipBackgroundColor: Color?
    public var scopeChipTextColor: Color?
    /// Drawn on an **admin's** chip only, as v5 draws it (V5:233–234).
    public var scopeChipStrokeColor: Color?
    public var scopeChipStrokeWidth: CGFloat?
    /// Unset, the chip is a capsule — v5's "half the line height, plus four" (V5:252).
    public var scopeChipCornerRadius: CGFloat?
    public var scopeChipPaddingHorizontal: CGFloat?
    public var scopeChipPaddingVertical: CGFloat?

    public var separatorColor: Color?
    public var separatorHeight: CGFloat?

    // Selection toolbar — toolbar items, which the system places and draws.
    public var discardSelectionIcon: Image?
    public var discardSelectionIconTint: Color?
    public var submitSelectionIcon: Image?
    public var submitSelectionIconTint: Color?
    public var selectionCountTextColor: Color?
    public var selectionCountTextFont: Font?

    /// The selection checkbox. By default it is v5's pair of SF Symbols, tinted by
    /// `checkBoxCheckedBackgroundColor` and `checkBoxStrokeColor`. Setting any of the other
    /// five draws the box from its parts instead.
    public var checkBoxStrokeWidth: CGFloat?
    public var checkBoxCornerRadius: CGFloat?
    public var checkBoxStrokeColor: Color?
    public var checkBoxBackgroundColor: Color?
    public var checkBoxCheckedBackgroundColor: Color?
    public var checkBoxSelectIcon: Image?
    public var checkBoxSelectIconTint: Color?

    public var avatarStyle: AvatarStyle?
    /// The presence dot.
    public var statusIndicatorStyle: StatusIndicatorStyle?
    public var emptyStateStyle: StateViewStyle?
    public var errorStateStyle: StateViewStyle?
    /// Compose's `loadingStateStyle` — the shimmer's surface colour.
    public var loadingStateSurfaceColor: Color?

    // iOS-only, as on the groups list: v5 paints this screen's bar and tints its items.
    /// The navigation bar's fill. Left unset it is the list's background **unless the bar is
    /// Liquid Glass**, when the system's material is kept (plan D2).
    public var navigationBarBackgroundColor: Color?
    /// The bar buttons' tint — back, discard, submit.
    public var navigationBarItemsTintColor: Color?
    /// The scope sheet.
    public var scopeChangeStyle: ScopeChangeStyle?

    public init() {}
}

// MARK: - Resolution

/// The chip, with nothing left to decide.
package struct ResolvedScopeChipStyle {
    public let font: Font
    public let ownerBackgroundColor: Color, ownerTextColor: Color
    public let backgroundColor: Color, textColor: Color
    public let strokeColor: Color, strokeWidth: CGFloat
    /// `nil` is a capsule.
    public let cornerRadius: CGFloat?
    public let paddingHorizontal: CGFloat, paddingVertical: CGFloat
}

/// The row's style with nothing left to decide. v5's numbers: a 40-pt avatar, a 14-pt
/// presence dot with a 2-pt ring the colour of the list behind it, a 24-pt checkbox.
package struct ResolvedGroupMemberItemStyle {
    public let backgroundColor: Color
    public let selectedBackgroundColor: Color?
    public let titleColor: Color, titleFont: Font
    public let avatarSize: CGFloat, avatarBackground: Color, avatarTextColor: Color, avatarFont: Font
    public let statusSize: CGFloat, statusRingWidth: CGFloat, statusRingColor: Color, statusColor: Color
    public let chip: ResolvedScopeChipStyle
    public let checkBoxSize: CGFloat
    public let checkBoxCheckedColor: Color, checkBoxStrokeColor: Color
    public let checkBoxParts: ResolvedGroupListItemStyle.CheckBoxParts?
    public let separatorColor: Color, separatorHeight: CGFloat
}

/// Resolved once per body. Takes the render path and Reduce Transparency because one value
/// here — the navigation bar's fill — depends on whether the bar is Liquid Glass, and that
/// question has exactly one place to be asked.
package struct ResolvedGroupMembersStyle {
    public let scaffold: ResolvedScaffoldStyle
    public let backgroundColor: Color
    public let strokeColor: Color, strokeWidth: CGFloat, cornerRadius: CGFloat
    /// `nil` leaves the bar to the system — its material on iOS 26.
    public let navigationBarBackgroundColor: Color?
    public let navigationBarItemsTintColor: Color
    public let item: ResolvedGroupMemberItemStyle
    public let emptyState: ResolvedGroupsStateStyle
    public let errorState: ResolvedGroupsStateStyle
    public let retry: ResolvedGroupsRetryStyle
    public let shimmerSurface: Color
    /// The three swipe actions' fills — v5's (V5:268–354).
    public let scopeActionColor: Color, banActionColor: Color, kickActionColor: Color
    public let scopeChange: ResolvedScopeChangeStyle
    public let chromeBackgroundIsMaterial: Bool

    public init(_ s: CometChatGroupMembersStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1                 // V5S:34
        strokeColor = s.strokeColor ?? .clear
        strokeWidth = s.strokeWidth ?? 0
        cornerRadius = s.cornerRadius ?? 0

        // The one gate. v5 paints the bar; on Liquid Glass the Kit tints a system surface
        // but never repaints it, so the default steps aside there (plan D2, glass.md §2).
        chromeBackgroundIsMaterial = GlassRendering.isMaterial(
            renderPath: renderPath, reduceTransparency: reduceTransparency)
        navigationBarBackgroundColor = s.navigationBarBackgroundColor
            ?? (chromeBackgroundIsMaterial ? nil : backgroundColor)          // V5S:50
        navigationBarItemsTintColor = s.navigationBarItemsTintColor ?? c.iconTintHighlight

        let a = s.avatarStyle ?? .init()
        let si = s.statusIndicatorStyle ?? .init()
        let chip = ResolvedScopeChipStyle(
            font: s.itemScopeTextFont ?? t.caption1Regular,                                  // V5:244
            ownerBackgroundColor: s.scopeChipOwnerBackgroundColor ?? c.primary,              // V5:227
            ownerTextColor: s.scopeChipOwnerTextColor ?? c.textWhite,                        // V5:228
            backgroundColor: s.scopeChipBackgroundColor ?? c.extendedPrimary100,             // V5:231
            textColor: s.itemScopeTextColor ?? s.scopeChipTextColor ?? c.primary,            // V5:232
            strokeColor: s.scopeChipStrokeColor ?? c.primary,                                // V5:233
            strokeWidth: s.scopeChipStrokeWidth ?? 1,                                        // V5:234
            cornerRadius: s.scopeChipCornerRadius,                                           // V5:252
            paddingHorizontal: s.scopeChipPaddingHorizontal ?? 12,                           // V5:246–251
            paddingVertical: s.scopeChipPaddingVertical ?? 4)
        let parts: ResolvedGroupListItemStyle.CheckBoxParts?
        if s.checkBoxStrokeWidth != nil || s.checkBoxCornerRadius != nil || s.checkBoxBackgroundColor != nil
            || s.checkBoxSelectIcon != nil || s.checkBoxSelectIconTint != nil {
            parts = .init(strokeWidth: s.checkBoxStrokeWidth ?? 1, cornerRadius: s.checkBoxCornerRadius ?? 4,
                          backgroundColor: s.checkBoxBackgroundColor ?? .clear,
                          selectIcon: s.checkBoxSelectIcon ?? Image(systemName: "checkmark"),
                          selectIconTint: s.checkBoxSelectIconTint ?? c.white)
        } else {
            parts = nil
        }
        item = ResolvedGroupMemberItemStyle(
            backgroundColor: s.itemBackgroundColor ?? .clear,
            selectedBackgroundColor: s.itemSelectedBackgroundColor,
            titleColor: s.itemTitleColor ?? c.textPrimary,                   // V5S:72
            titleFont: s.itemTitleFont ?? t.heading4Medium,                  // V5S:74
            avatarSize: a.size ?? 40,                                        // V5LI:68–70
            avatarBackground: a.backgroundColor ?? c.avatarFallbackBackground,
            avatarTextColor: a.textColor ?? c.avatarFallbackText,
            avatarFont: a.font ?? t.heading2Bold,
            statusSize: si.size ?? 14,                                       // V5LI:190
            statusRingWidth: si.strokeWidth ?? 2,                            // V5:21
            statusRingColor: si.strokeColor ?? backgroundColor,              // V5:22
            statusColor: si.backgroundColor ?? c.success,                    // V5:20
            chip: chip,
            checkBoxSize: 24,                                                // V5LI:183
            checkBoxCheckedColor: s.checkBoxCheckedBackgroundColor ?? c.iconTintHighlight,   // V5S:26
            checkBoxStrokeColor: s.checkBoxStrokeColor ?? c.strokeDefault,                   // V5S:28
            checkBoxParts: parts,
            separatorColor: s.separatorColor ?? c.strokeLight,
            separatorHeight: s.separatorHeight ?? 1)

        let empty = s.emptyStateStyle ?? .init(), error = s.errorStateStyle ?? .init()
        emptyState = ResolvedGroupsStateStyle(
            titleColor: empty.titleColor ?? c.textPrimary, titleFont: empty.titleFont ?? t.heading3Bold,
            subtitleColor: empty.subtitleColor ?? c.textSecondary,
            subtitleFont: empty.subtitleFont ?? t.bodyRegular,
            // v5's empty image is an SF Symbol, tinted (V5:79).
            icon: Image(systemName: "person.fill"), iconTint: empty.iconTint ?? c.neutral300)
        errorState = ResolvedGroupsStateStyle(
            titleColor: error.titleColor ?? c.textPrimary, titleFont: error.titleFont ?? t.heading3Bold,
            subtitleColor: error.subtitleColor ?? c.textSecondary,
            subtitleFont: error.subtitleFont ?? t.bodyRegular,
            // v5 leaves this screen's 120-pt image slot blank (V5:75–76); the library's own
            // error art fills it, as on the groups list.
            icon: Image(.errorState), iconTint: error.iconTint)
        retry = ResolvedGroupsRetryStyle(
            textColor: c.primaryButtonText, textFont: t.buttonMedium,
            backgroundColor: c.primaryButtonBackground, strokeColor: .clear, strokeWidth: 0, cornerRadius: 8)
        shimmerSurface = s.loadingStateSurfaceColor ?? c.background3

        scopeActionColor = c.primary                                         // V5:283
        banActionColor = c.warning                                           // V5:318
        kickActionColor = c.error                                            // V5:349
        scopeChange = ResolvedScopeChangeStyle(s.scopeChangeStyle ?? .init(), theme: theme,
                                               colorScheme: colorScheme)

        scaffold = ResolvedScaffoldStyle(
            backgroundColor: backgroundColor,
            titleColor: s.titleColor ?? c.textPrimary, titleFont: s.titleFont ?? t.heading2Bold,
            toolbarSeparatorColor: c.strokeLight, showToolbarSeparator: false,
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
