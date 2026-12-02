import SwiftUI
import UIKit
import CometChatCore

/// The notification feed's style (notificationfeed/plan.md NF-D12): Compose's
/// `CometChatNotificationFeedStyle` field names (CST), plus the Kotlin toolkit's two fonts
/// (KST `headerTitleTypeface`, `timestampTypeface`), with v5's defaults (`NotificationFeedStyle`,
/// V5S) mapped to v6 tokens. Sparse — resolved at render, so two themes render side by side.
///
/// **Every field is live.** Compose's fields nothing reads (`cardPriceColor`, the secondary-button
/// trio, `buttonBorderRadius`, `separatorColor`, `unreadIndicatorColor`) are not carried (NF-A9);
/// the card's title, description and primary-button colours reach the cards renderer as its theme
/// override, as v5 does (V5C `:189-205`).
public struct CometChatNotificationFeedStyle: Equatable, Sendable {
    // Screen
    /// The list's and the states' background. Default `background2` (CST `:96`; v5's table).
    public var backgroundColor: Color?
    // Header
    /// The chip rail and, off Liquid Glass, the bar. Default `background1` (V5S `:111`).
    public var headerBackgroundColor: Color?
    /// Default `textPrimary` (V5S `:22`).
    public var headerTitleColor: Color?
    /// Default `heading1Bold` — v5's 24 bold (V5S `:20`; KST `headerTitleTypeface`).
    public var headerTitleFont: Font?
    // Filter chips (V5S `:47-55`)
    /// Default `primary`.
    public var chipActiveBackgroundColor: Color?
    /// Default `white`.
    public var chipActiveTextColor: Color?
    /// Default `background1`.
    public var chipInactiveBackgroundColor: Color?
    /// Default `textSecondary` — v5's, for every inactive chip (NF-B14).
    public var chipInactiveTextColor: Color?
    /// The inactive chip's 1-pt border. Default `strokeDefault`.
    public var chipBorderColor: Color?
    // Badges (V5S `:57-62`)
    /// Default `extendedPrimary50`.
    public var badgeActiveBackgroundColor: Color?
    /// Default `extendedPrimary200`.
    public var badgeActiveBorderColor: Color?
    /// Default `textHighlight`.
    public var badgeActiveTextColor: Color?
    /// Default `neutral600`.
    public var badgeInactiveBackgroundColor: Color?
    /// Default `white`.
    public var badgeInactiveTextColor: Color?
    // The category + time line (V5S `:64-67`)
    /// Default `textSecondary`.
    public var timestampTextColor: Color?
    /// Default `caption1Regular` (KST `timestampTypeface`).
    public var timestampFont: Font?
    // The card's container (V5S `:69-72`)
    /// Default clear.
    public var cardBackgroundColor: Color?
    /// Default clear.
    public var cardBorderColor: Color?
    /// Default 12.
    public var cardBorderRadius: CGFloat?
    /// Default 0.
    public var cardBorderWidth: CGFloat?
    // The card's content — the renderer's theme override; unset keeps the renderer's own theme
    public var cardTitleColor: Color?
    public var cardDescriptionColor: Color?
    public var primaryButtonBackgroundColor: Color?
    public var primaryButtonTextColor: Color?
    // Empty / error (CST `:43-44`)
    /// Both states' title. Default `textPrimary`.
    public var emptyTitleColor: Color?
    /// Both states' subtitle. Default `textSecondary` (V5S `:39`, `:33`).
    public var emptyDescriptionColor: Color?

    public init() {}
}

/// Resolved once per body (`s.x ?? theme.y`).
public struct ResolvedNotificationFeedStyle {
    public let scaffold: ResolvedScaffoldStyle
    public let backgroundColor: Color
    public let headerBackgroundColor: Color
    public let headerTitleColor: Color, headerTitleFont: Font
    public let chipActiveBackgroundColor: Color, chipActiveTextColor: Color
    public let chipInactiveBackgroundColor: Color, chipInactiveTextColor: Color
    public let chipBorderColor: Color, chipFont: Font
    public let badgeActiveBackgroundColor: Color, badgeActiveBorderColor: Color, badgeActiveTextColor: Color
    public let badgeInactiveBackgroundColor: Color, badgeInactiveTextColor: Color, badgeFont: Font
    public let timestampTextColor: Color, timestampFont: Font
    public let cardBackgroundColor: Color, cardBorderColor: Color
    public let cardBorderRadius: CGFloat, cardBorderWidth: CGFloat
    public let stateTitleColor: Color, stateTitleFont: Font
    public let stateSubtitleColor: Color, stateSubtitleFont: Font
    public let retryBackgroundColor: Color, retryTextColor: Color, retryFont: Font
    public let footerTextColor: Color, footerRetryColor: Color, footerIconColor: Color, footerFont: Font
    public let shimmerCardColor: Color, shimmerBorderColor: Color, shimmerBarColor: Color
    public let backIconTint: Color
    /// True on Liquid Glass: the bar is the system's.
    public let chromeBackgroundIsMaterial: Bool
    /// The renderer's override; `nil` when no content field is set.
    let cardTheme: CardTheme?

    public init(_ s: CometChatNotificationFeedStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        chromeBackgroundIsMaterial = GlassRendering.isMaterial(renderPath: renderPath,
                                                               reduceTransparency: reduceTransparency)
        backgroundColor = s.backgroundColor ?? c.background2
        headerBackgroundColor = s.headerBackgroundColor ?? c.background1
        headerTitleColor = s.headerTitleColor ?? c.textPrimary
        headerTitleFont = s.headerTitleFont ?? t.heading1Bold
        chipActiveBackgroundColor = s.chipActiveBackgroundColor ?? c.primary
        chipActiveTextColor = s.chipActiveTextColor ?? c.white
        chipInactiveBackgroundColor = s.chipInactiveBackgroundColor ?? c.background1
        chipInactiveTextColor = s.chipInactiveTextColor ?? c.textSecondary
        chipBorderColor = s.chipBorderColor ?? c.strokeDefault
        chipFont = t.bodyBold                                                    // V5S :49, :52
        badgeActiveBackgroundColor = s.badgeActiveBackgroundColor ?? c.extendedPrimary50
        badgeActiveBorderColor = s.badgeActiveBorderColor ?? c.extendedPrimary200
        badgeActiveTextColor = s.badgeActiveTextColor ?? c.textHighlight
        badgeInactiveBackgroundColor = s.badgeInactiveBackgroundColor ?? c.neutral600
        badgeInactiveTextColor = s.badgeInactiveTextColor ?? c.white
        badgeFont = t.caption1Medium                                             // V5S :62
        timestampTextColor = s.timestampTextColor ?? c.textSecondary
        timestampFont = s.timestampFont ?? t.caption1Regular
        cardBackgroundColor = s.cardBackgroundColor ?? .clear
        cardBorderColor = s.cardBorderColor ?? .clear
        cardBorderRadius = s.cardBorderRadius ?? 12
        cardBorderWidth = s.cardBorderWidth ?? 0
        stateTitleColor = s.emptyTitleColor ?? c.textPrimary
        stateTitleFont = t.heading3Bold                                          // V5S :25, :37
        stateSubtitleColor = s.emptyDescriptionColor ?? c.textSecondary
        stateSubtitleFont = t.bodyRegular
        retryBackgroundColor = c.primary                                         // V5S :31
        retryTextColor = c.primaryButtonText
        retryFont = t.buttonMedium
        footerTextColor = c.textSecondary                                        // CL :127-131
        footerRetryColor = c.primary                                             // NF-A10
        footerIconColor = c.error
        footerFont = t.bodyRegular
        shimmerCardColor = c.background1                                         // V5SH :48-53
        shimmerBorderColor = c.strokeLight
        shimmerBarColor = c.background3
        backIconTint = c.iconTintPrimary
        let empty = ResolvedStateViewStyle(
            StateViewStyle(titleColor: stateTitleColor, titleFont: stateTitleFont,
                           subtitleColor: stateSubtitleColor, subtitleFont: stateSubtitleFont),
            theme: theme, colorScheme: colorScheme)
        scaffold = ResolvedScaffoldStyle(
            backgroundColor: backgroundColor, titleColor: headerTitleColor, titleFont: headerTitleFont,
            toolbarSeparatorColor: c.strokeLight, showToolbarSeparator: false,
            searchBackgroundColor: c.background3, searchTextColor: c.textPrimary,
            searchPlaceholderColor: c.textTertiary, searchCornerRadius: theme.shapes.extraLarge,
            emptyState: empty, errorState: empty,
            shimmer: ResolvedShimmerStyle(surface: shimmerBarColor, avatarSize: 0),
            chromeBackgroundIsMaterial: chromeBackgroundIsMaterial)
        var card = CardTheme()
        card.textColor = s.cardTitleColor.map { CardTheme.value(UIColor($0)) }
        card.secondaryTextColor = s.cardDescriptionColor.map { CardTheme.value(UIColor($0)) }
        card.buttonFilledBg = s.primaryButtonBackgroundColor.map { CardTheme.value(UIColor($0)) }
        card.buttonFilledText = s.primaryButtonTextColor.map { CardTheme.value(UIColor($0)) }
        cardTheme = card.isEmpty ? nil : card
    }
}
