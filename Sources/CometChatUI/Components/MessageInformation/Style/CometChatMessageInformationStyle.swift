import SwiftUI
import CometChatCore

// Sparse overrides resolved at render: every property Optional, so a style carries only
// deliberate changes and the theme flows through the rest.
//
// Compose's `CometChatMessageInformationStyle` (`messageinformation/style/…Style.kt:44-79` at
// fd4ae7b16) under Compose's names, less `separatorColor` / `separatorHeight` — the Kotlin View
// toolkit draws no separators and is the API authority (MI11) — so the 19 are Kotlin's 19
// (`CometChatMessageInformationStyle.kt:19-50`). Defaults are v5's look (`MessageInformationStyle.swift`
// on master-v5): `background1` / `background2`, the row title `heading4Medium` `textPrimary`, the
// lines and dates `bodyRegular` `textSecondary`, the read tick `info`.

/// The message-information sheet's appearance — Compose's `CometChatMessageInformationStyle`.
public struct CometChatMessageInformationStyle: Equatable, Sendable {
    /// The sheet's background. Unset: the system sheet material on Liquid Glass, `background1` below.
    public var backgroundColor: Color?
    /// The container behind the inspected bubble. Default `background2`.
    public var backgroundHighlightColor: Color?
    /// The sheet's top corners — `.presentationCornerRadius`. Unset: the system's radius.
    public var cornerRadius: CGFloat?
    /// **Inert** (android-bugs.md MI10): Kotlin forces it to 0 and Compose never reads it.
    public var strokeWidth: CGFloat?
    /// **Inert** (MI10): Android paints the drag handle with it; the system grabber is not stylable.
    public var strokeColor: Color?
    /// The title's font. Unset: the system's inline navigation title.
    public var titleTextStyle: Font?
    /// The title's colour. Unset: the system's.
    public var titleTextColor: Color?
    /// A group row's name. Default `heading4Medium`.
    public var itemNameTextStyle: Font?
    /// Default `textPrimary`.
    public var itemNameTextColor: Color?
    /// "Read" — a group row's line and the one-to-one title. Default `bodyRegular`.
    public var itemReadTextStyle: Font?
    /// Default `textSecondary` on a group row, `textPrimary` on the one-to-one title.
    public var itemReadTextColor: Color?
    /// The date beside / under "Read". Default `bodyRegular`.
    public var itemReadDateTextStyle: Font?
    /// Default `textSecondary`.
    public var itemReadDateTextColor: Color?
    /// "Delivered" — as "Read".
    public var itemDeliveredTextStyle: Font?
    public var itemDeliveredTextColor: Color?
    /// The date beside / under "Delivered".
    public var itemDeliveredDateTextStyle: Font?
    public var itemDeliveredDateTextColor: Color?
    /// A group row's 40 pt avatar.
    public var itemAvatarStyle: AvatarStyle?
    /// The one-to-one ticks: `readTint` (default `info`, v5's) and `deliveredTint` (default
    /// `iconTintSecondary`); `sentTint` / `failedTint` are not drawn.
    public var messageReceiptStyle: ReceiptStyle?

    /// Creates a style; every `nil` property takes its default.
    public init(
        backgroundColor: Color? = nil,
        backgroundHighlightColor: Color? = nil,
        cornerRadius: CGFloat? = nil,
        strokeWidth: CGFloat? = nil,
        strokeColor: Color? = nil,
        titleTextStyle: Font? = nil,
        titleTextColor: Color? = nil,
        itemNameTextStyle: Font? = nil,
        itemNameTextColor: Color? = nil,
        itemReadTextStyle: Font? = nil,
        itemReadTextColor: Color? = nil,
        itemReadDateTextStyle: Font? = nil,
        itemReadDateTextColor: Color? = nil,
        itemDeliveredTextStyle: Font? = nil,
        itemDeliveredTextColor: Color? = nil,
        itemDeliveredDateTextStyle: Font? = nil,
        itemDeliveredDateTextColor: Color? = nil,
        itemAvatarStyle: AvatarStyle? = nil,
        messageReceiptStyle: ReceiptStyle? = nil
    ) {
        self.backgroundColor = backgroundColor
        self.backgroundHighlightColor = backgroundHighlightColor
        self.cornerRadius = cornerRadius
        self.strokeWidth = strokeWidth
        self.strokeColor = strokeColor
        self.titleTextStyle = titleTextStyle
        self.titleTextColor = titleTextColor
        self.itemNameTextStyle = itemNameTextStyle
        self.itemNameTextColor = itemNameTextColor
        self.itemReadTextStyle = itemReadTextStyle
        self.itemReadTextColor = itemReadTextColor
        self.itemReadDateTextStyle = itemReadDateTextStyle
        self.itemReadDateTextColor = itemReadDateTextColor
        self.itemDeliveredTextStyle = itemDeliveredTextStyle
        self.itemDeliveredTextColor = itemDeliveredTextColor
        self.itemDeliveredDateTextStyle = itemDeliveredDateTextStyle
        self.itemDeliveredDateTextColor = itemDeliveredDateTextColor
        self.itemAvatarStyle = itemAvatarStyle
        self.messageReceiptStyle = messageReceiptStyle
    }
}

// MARK: - Resolution

/// ``CometChatMessageInformationStyle`` with the theme applied — computed once per `body`.
package struct ResolvedMessageInformationStyle {
    /// The sheet's background; `nil` leaves the system sheet material (the glass path, unset).
    public let backgroundColor: Color?
    public let backgroundHighlightColor: Color
    public let cornerRadius: CGFloat?
    public let titleTextStyle: Font?
    public let titleTextColor: Color?
    public let itemNameTextStyle: Font
    public let itemNameTextColor: Color
    /// "Read" / "Delivered" on a group row.
    public let itemReadTextStyle: Font
    public let itemReadTextColor: Color
    public let itemReadDateTextStyle: Font
    public let itemReadDateTextColor: Color
    public let itemDeliveredTextStyle: Font
    public let itemDeliveredTextColor: Color
    public let itemDeliveredDateTextStyle: Font
    public let itemDeliveredDateTextColor: Color
    /// The one-to-one titles' colours — v5's row title (`listItemTitleTextColor`, `.label`), so
    /// `textPrimary` unless ``CometChatMessageInformationStyle/itemReadTextColor`` /
    /// ``CometChatMessageInformationStyle/itemDeliveredTextColor`` is set.
    public let userReadTitleColor: Color
    public let userDeliveredTitleColor: Color
    public let avatarSize: CGFloat
    public let avatarBackground: Color
    public let avatarTextColor: Color
    public let avatarFont: Font
    public let readTint: Color
    public let deliveredTint: Color
    /// The shimmer's blocks — the list screens' surface, `background3`.
    public let shimmerSurface: Color
    /// Whether the sheet's background is the glass material — the one rule,
    /// `GlassRendering.isMaterial`.
    public let chromeBackgroundIsMaterial: Bool

    public init(_ s: CometChatMessageInformationStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme)
        let t = theme.typography
        chromeBackgroundIsMaterial = GlassRendering.isMaterial(renderPath: renderPath,
                                                               reduceTransparency: reduceTransparency)
        // Glass is tinted, never repainted: the default steps aside on the glass path.
        backgroundColor = s.backgroundColor ?? (chromeBackgroundIsMaterial ? nil : c.background1)
        backgroundHighlightColor = s.backgroundHighlightColor ?? c.background2
        cornerRadius = s.cornerRadius
        titleTextStyle = s.titleTextStyle
        titleTextColor = s.titleTextColor
        itemNameTextStyle = s.itemNameTextStyle ?? t.heading4Medium
        itemNameTextColor = s.itemNameTextColor ?? c.textPrimary
        itemReadTextStyle = s.itemReadTextStyle ?? t.bodyRegular
        itemReadTextColor = s.itemReadTextColor ?? c.textSecondary
        itemReadDateTextStyle = s.itemReadDateTextStyle ?? t.bodyRegular
        itemReadDateTextColor = s.itemReadDateTextColor ?? c.textSecondary
        itemDeliveredTextStyle = s.itemDeliveredTextStyle ?? t.bodyRegular
        itemDeliveredTextColor = s.itemDeliveredTextColor ?? c.textSecondary
        itemDeliveredDateTextStyle = s.itemDeliveredDateTextStyle ?? t.bodyRegular
        itemDeliveredDateTextColor = s.itemDeliveredDateTextColor ?? c.textSecondary
        userReadTitleColor = s.itemReadTextColor ?? c.textPrimary
        userDeliveredTitleColor = s.itemDeliveredTextColor ?? c.textPrimary
        let a = s.itemAvatarStyle ?? .init()
        avatarSize = a.size ?? MessageInformationMetrics.avatarSize
        avatarBackground = a.backgroundColor ?? c.avatarFallbackBackground
        avatarTextColor = a.textColor ?? c.avatarFallbackText
        avatarFont = a.font ?? t.heading2Bold
        let r = s.messageReceiptStyle ?? .init()
        readTint = r.readTint ?? c.info
        deliveredTint = r.deliveredTint ?? c.iconTintSecondary
        shimmerSurface = c.background3
    }
}

// MARK: - Metrics

/// v5's geometry (`CometChatMessageInformation.swift` and `CometChatListItem.swift` on master-v5).
/// The theme has no spacing tokens, so these are literals named after v5's.
public enum MessageInformationMetrics {
    /// The bubble container's inset on every side — `Padding.p5` (VMI `:185-195`).
    public static let bubbleInset: CGFloat = 20
    /// A row's top and bottom margin — `Spacing.s3`.
    public static let rowVertical: CGFloat = 12
    /// A row's leading and trailing margin — `Spacing.s4`.
    public static let rowHorizontal: CGFloat = 16
    /// The group row's avatar.
    public static let avatarSize: CGFloat = 40
    /// Avatar to text — `s3`.
    public static let avatarGap: CGFloat = 12
    /// Title to subtitle (VLI `:93`).
    public static let titleGap: CGFloat = 5
    /// The one-to-one tick (VMI `:285-299`).
    public static let tickSize: CGFloat = 16
    /// The loading rows — the Kotlin toolkit's thirty (`CometChatMessageInformation.kt:147`).
    public static let shimmerRows = 30
}
