import UIKit
import CometChatCore
import CometChatCardsSwift

/// The notification feed's style, in UIKit's currency — **v5's `NotificationFeedStyle`, name for
/// name** (V5S `:12-117`). Each colour and font is optional and falls back to v5's default,
/// resolved from `CometChatUIKitTheme` when the screen draws; v5's hex literals map to tokens
/// (notificationfeed/plan.md §4). v5's `CometChatCornerStyle` fields are `CGFloat` here.
///
/// **Inert, as in v5** — declared there and read nowhere, carried so a v5 app's styling code
/// compiles: `largeTitleFont` / `largeTitleColor` (large titles are off), `tableViewSeparator` (no
/// separators), `cardSubtitleFont` / `cardSubtitleColor`, `cardDescriptionFont`, `primaryButtonFont`
/// / `primaryButtonCornerRadius`, the five `secondaryButton*`, `unreadIndicatorColor` (no unread
/// mark — NF-A9) and `headerHeight`. `cardTitleColor`, `cardDescriptionColor`,
/// `primaryButtonBackgroundColor`, `primaryButtonTextColor` and `cardTitleFont`'s family reach the
/// cards renderer as its theme override (``cardThemeOverride``), as in v5 (V5C `:189-205`).
@objc(NotificationFeedStyle)
public final class NotificationFeedStyle: NSObject {

    // MARK: Container
    /// The list's background. Default `background2` (v5's table, V5F `:285`).
    @objc public var backgroundColor: UIColor?
    @objc public var borderWidth: CGFloat = 0
    @objc public var borderColor: UIColor?
    @objc public var cornerRadius: CGFloat = 0

    // MARK: Header
    /// The leading title. Default 24 bold (`heading1Bold`, V5S `:20`).
    @objc public var titleFont: UIFont?
    /// Inert.
    @objc public var largeTitleFont: UIFont?
    /// Default `textPrimary`.
    @objc public var titleColor: UIColor?
    /// Inert.
    @objc public var largeTitleColor: UIColor?
    /// The bar's fill on the fallback path.
    @objc public var navigationBarTintColor: UIColor?
    /// The bar items' tint. Default `iconTintPrimary`.
    @objc public var navigationBarItemsTintColor: UIColor?
    /// Inert — the bar's height is the system's.
    @objc public var headerHeight: CGFloat = 64
    /// The chip rail and, off Liquid Glass, the bar. Default `background1`.
    @objc public var headerBackgroundColor: UIColor?
    /// The bar's shadow on the fallback path. Default clear.
    @objc public var headerBorderColor: UIColor?

    // MARK: Error state
    @objc public var errorTitleTextFont: UIFont?
    @objc public var errorTitleTextColor: UIColor?
    @objc public var errorSubTitleFont: UIFont?
    @objc public var errorSubTitleTextColor: UIColor?
    /// Android's Retry (CS `:98-118`) in v5's look. Default `buttonText` on `primary`, radius 8.
    @objc public var retryButtonTextColor: UIColor?
    @objc public var retryButtonTextFont: UIFont?
    @objc public var retryButtonBackgroundColor: UIColor?
    @objc public var retryButtonBorderColor: UIColor?
    @objc public var retryButtonBorderWidth: CGFloat = 0
    @objc public var retryButtonCornerRadius: CGFloat = 8

    // MARK: Empty state
    @objc public var emptyTitleTextFont: UIFont?
    @objc public var emptyTitleTextColor: UIColor?
    @objc public var emptySubTitleFont: UIFont?
    @objc public var emptySubTitleTextColor: UIColor?

    /// Inert — the list has no separators.
    @objc public var tableViewSeparator: UIColor?

    // MARK: Chips (V5S `:47-55`)
    /// Default `primary`.
    @objc public var chipActiveBackgroundColor: UIColor?
    /// Default `white`.
    @objc public var chipActiveTextColor: UIColor?
    /// Default `bodyBold`.
    @objc public var chipActiveTextFont: UIFont?
    /// Default `background1`.
    @objc public var chipInactiveBackgroundColor: UIColor?
    /// Default `textSecondary`.
    @objc public var chipInactiveTextColor: UIColor?
    /// Default `bodyBold`.
    @objc public var chipInactiveTextFont: UIFont?
    /// Default `strokeDefault`.
    @objc public var chipBorderColor: UIColor?
    @objc public var chipBorderWidth: CGFloat = 1
    @objc public var chipCornerRadius: CGFloat = 17

    // MARK: Badges (V5S `:57-62`)
    /// Default `extendedPrimary50`.
    @objc public var badgeActiveBackgroundColor: UIColor?
    /// Default `extendedPrimary200`.
    @objc public var badgeActiveBorderColor: UIColor?
    /// Default `textHighlight`.
    @objc public var badgeActiveTextColor: UIColor?
    /// Default `neutral600`.
    @objc public var badgeInactiveBackgroundColor: UIColor?
    /// Default `white`.
    @objc public var badgeInactiveTextColor: UIColor?
    /// Default `caption1Medium`.
    @objc public var badgeTextFont: UIFont?

    // MARK: The category + time line (V5S `:64-67`)
    /// The category. Default `textSecondary`.
    @objc public var timestampHeaderTextColor: UIColor?
    /// Default `caption1Regular`.
    @objc public var timestampHeaderFont: UIFont?
    /// The time. Default `textSecondary`.
    @objc public var timestampValueColor: UIColor?
    /// Default `caption1Regular`.
    @objc public var timestampValueFont: UIFont?

    // MARK: The card's container (V5S `:69-72`)
    /// Default clear.
    @objc public var cardBackgroundColor: UIColor?
    /// Default clear.
    @objc public var cardBorderColor: UIColor?
    @objc public var cardBorderRadius: CGFloat = 12
    @objc public var cardBorderWidth: CGFloat = 0

    // MARK: The card's content — the renderer's theme override (V5S `:74-93`)
    /// Its family becomes the renderer's font family.
    @objc public var cardTitleFont: UIFont?
    @objc public var cardTitleColor: UIColor?
    /// Inert.
    @objc public var cardSubtitleFont: UIFont?
    /// Inert.
    @objc public var cardSubtitleColor: UIColor?
    /// Inert.
    @objc public var cardDescriptionFont: UIFont?
    @objc public var cardDescriptionColor: UIColor?
    @objc public var primaryButtonBackgroundColor: UIColor?
    @objc public var primaryButtonTextColor: UIColor?
    /// Inert.
    @objc public var primaryButtonFont: UIFont?
    /// Inert.
    @objc public var primaryButtonCornerRadius: CGFloat = 8
    /// Inert ×5.
    @objc public var secondaryButtonBackgroundColor: UIColor?
    @objc public var secondaryButtonTextColor: UIColor?
    @objc public var secondaryButtonBorderColor: UIColor?
    @objc public var secondaryButtonFont: UIFont?
    @objc public var secondaryButtonCornerRadius: CGFloat = 8

    /// Inert — no unread mark is drawn (NF-A9).
    @objc public var unreadIndicatorColor: UIColor?

    public override init() { super.init() }

    /// The renderer's override: only the fields that are set, so an untouched style leaves the
    /// renderer's own theme (v5 compares against its defaults, V5C `:189-205`).
    public var cardThemeOverride: CometChatCardThemeOverride? {
        var o = CometChatCardThemeOverride()
        var changed = false
        func value(_ color: UIColor?) -> CometChatCardColorValue? {
            guard let color else { return nil }
            changed = true
            return CometChatCardColorValue(light: Self.hex(color, .light), dark: Self.hex(color, .dark))
        }
        o.textColor = value(cardTitleColor)
        o.secondaryTextColor = value(cardDescriptionColor)
        o.buttonFilledBg = value(primaryButtonBackgroundColor)
        o.buttonFilledText = value(primaryButtonTextColor)
        if let family = cardTitleFont?.familyName {
            o.fontFamily = family
            changed = true
        }
        return changed ? o : nil
    }

    static func hex(_ color: UIColor, _ style: UIUserInterfaceStyle) -> String {
        let resolved = color.resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(r), byte(g), byte(b))
    }

    /// A field-by-field copy — every instance starts from the static default without sharing it.
    @objc public func copied() -> NotificationFeedStyle {
        let c = NotificationFeedStyle()
        c.backgroundColor = backgroundColor; c.borderWidth = borderWidth; c.borderColor = borderColor
        c.cornerRadius = cornerRadius
        c.titleFont = titleFont; c.largeTitleFont = largeTitleFont; c.titleColor = titleColor
        c.largeTitleColor = largeTitleColor; c.navigationBarTintColor = navigationBarTintColor
        c.navigationBarItemsTintColor = navigationBarItemsTintColor; c.headerHeight = headerHeight
        c.headerBackgroundColor = headerBackgroundColor; c.headerBorderColor = headerBorderColor
        c.errorTitleTextFont = errorTitleTextFont; c.errorTitleTextColor = errorTitleTextColor
        c.errorSubTitleFont = errorSubTitleFont; c.errorSubTitleTextColor = errorSubTitleTextColor
        c.retryButtonTextColor = retryButtonTextColor; c.retryButtonTextFont = retryButtonTextFont
        c.retryButtonBackgroundColor = retryButtonBackgroundColor; c.retryButtonBorderColor = retryButtonBorderColor
        c.retryButtonBorderWidth = retryButtonBorderWidth; c.retryButtonCornerRadius = retryButtonCornerRadius
        c.emptyTitleTextFont = emptyTitleTextFont; c.emptyTitleTextColor = emptyTitleTextColor
        c.emptySubTitleFont = emptySubTitleFont; c.emptySubTitleTextColor = emptySubTitleTextColor
        c.tableViewSeparator = tableViewSeparator
        c.chipActiveBackgroundColor = chipActiveBackgroundColor; c.chipActiveTextColor = chipActiveTextColor
        c.chipActiveTextFont = chipActiveTextFont; c.chipInactiveBackgroundColor = chipInactiveBackgroundColor
        c.chipInactiveTextColor = chipInactiveTextColor; c.chipInactiveTextFont = chipInactiveTextFont
        c.chipBorderColor = chipBorderColor; c.chipBorderWidth = chipBorderWidth; c.chipCornerRadius = chipCornerRadius
        c.badgeActiveBackgroundColor = badgeActiveBackgroundColor; c.badgeActiveBorderColor = badgeActiveBorderColor
        c.badgeActiveTextColor = badgeActiveTextColor; c.badgeInactiveBackgroundColor = badgeInactiveBackgroundColor
        c.badgeInactiveTextColor = badgeInactiveTextColor; c.badgeTextFont = badgeTextFont
        c.timestampHeaderTextColor = timestampHeaderTextColor; c.timestampHeaderFont = timestampHeaderFont
        c.timestampValueColor = timestampValueColor; c.timestampValueFont = timestampValueFont
        c.cardBackgroundColor = cardBackgroundColor; c.cardBorderColor = cardBorderColor
        c.cardBorderRadius = cardBorderRadius; c.cardBorderWidth = cardBorderWidth
        c.cardTitleFont = cardTitleFont; c.cardTitleColor = cardTitleColor
        c.cardSubtitleFont = cardSubtitleFont; c.cardSubtitleColor = cardSubtitleColor
        c.cardDescriptionFont = cardDescriptionFont; c.cardDescriptionColor = cardDescriptionColor
        c.primaryButtonBackgroundColor = primaryButtonBackgroundColor; c.primaryButtonTextColor = primaryButtonTextColor
        c.primaryButtonFont = primaryButtonFont; c.primaryButtonCornerRadius = primaryButtonCornerRadius
        c.secondaryButtonBackgroundColor = secondaryButtonBackgroundColor
        c.secondaryButtonTextColor = secondaryButtonTextColor
        c.secondaryButtonBorderColor = secondaryButtonBorderColor; c.secondaryButtonFont = secondaryButtonFont
        c.secondaryButtonCornerRadius = secondaryButtonCornerRadius
        c.unreadIndicatorColor = unreadIndicatorColor
        return c
    }
}
