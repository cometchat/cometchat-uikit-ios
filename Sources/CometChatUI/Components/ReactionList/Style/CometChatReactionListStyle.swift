import SwiftUI

// Sparse overrides resolved at render (reactionlist/CometChatUI.md §3): every property Optional,
// so a style carries only deliberate changes and the theme flows through the rest.
//
// Compose's 13 properties under Compose's names (`CometChatReactionListStyle.kt:32-46`), plus
// v5's `tabBackgroundColor` and the shimmer's style. Defaults are v5's look
// (`ReactionListStyle.swift`, `CometChatReactionList.swift` @ 0ae93423b) in v6's tokens.
//
// Four properties are carried and **inert**, as on Android (RL15): `strokeColor`, `strokeWidth`
// (Compose never reads them), `cornerRadius` (the sheet's radius is the system's, RL-Q11) and
// `itemStyle.backgroundColor` (neither Android toolkit draws it).

/// The reaction list's appearance — Compose's `CometChatReactionListStyle`.
public struct CometChatReactionListStyle: Equatable, Sendable {
    /// The content's background. Default `background1`; the sheet's own material is the system's.
    public var backgroundColor: Color?
    /// Carried, not applied — as Compose (RL15).
    public var strokeColor: Color?
    /// Carried, not applied — as Compose (RL15).
    public var strokeWidth: CGFloat?
    /// Carried, not applied — the sheet's radius is the system's (RL-Q11).
    public var cornerRadius: CGFloat?
    /// An inactive tab's label. Default `textSecondary`.
    public var tabTextColor: Color?
    /// The active tab's label. Default `textHighlight`.
    public var tabTextActiveColor: Color?
    /// A tab's label font. Default `bodyMedium`.
    public var tabTextStyle: Font?
    /// The 3 pt bar under the active tab. Default `primary`.
    public var tabActiveIndicatorColor: Color?
    /// A tab's background — v5's `reactionTabBackgroundColor`. Default clear.
    public var tabBackgroundColor: Color?
    /// The error text. Default `textSecondary` — v5's (Compose says `errorColor`).
    public var errorTextColor: Color?
    /// The error text's font. Default `bodyRegular`.
    public var errorTextStyle: Font?
    /// The line under the strip. Default `strokeDefault`. Drawn even with `hideSeparator`.
    public var separatorColor: Color?
    /// The line under the strip. Default 1 — v5's (Compose says 2).
    public var separatorHeight: CGFloat?
    /// The rows.
    public var itemStyle: CometChatReactionListItemStyle?
    /// The loading shimmer.
    public var shimmerStyle: CometChatReactionListShimmerStyle?

    /// Creates a style; every `nil` property takes its default.
    public init(
        backgroundColor: Color? = nil,
        strokeColor: Color? = nil,
        strokeWidth: CGFloat? = nil,
        cornerRadius: CGFloat? = nil,
        tabTextColor: Color? = nil,
        tabTextActiveColor: Color? = nil,
        tabTextStyle: Font? = nil,
        tabActiveIndicatorColor: Color? = nil,
        tabBackgroundColor: Color? = nil,
        errorTextColor: Color? = nil,
        errorTextStyle: Font? = nil,
        separatorColor: Color? = nil,
        separatorHeight: CGFloat? = nil,
        itemStyle: CometChatReactionListItemStyle? = nil,
        shimmerStyle: CometChatReactionListShimmerStyle? = nil
    ) {
        self.backgroundColor = backgroundColor
        self.strokeColor = strokeColor
        self.strokeWidth = strokeWidth
        self.cornerRadius = cornerRadius
        self.tabTextColor = tabTextColor
        self.tabTextActiveColor = tabTextActiveColor
        self.tabTextStyle = tabTextStyle
        self.tabActiveIndicatorColor = tabActiveIndicatorColor
        self.tabBackgroundColor = tabBackgroundColor
        self.errorTextColor = errorTextColor
        self.errorTextStyle = errorTextStyle
        self.separatorColor = separatorColor
        self.separatorHeight = separatorHeight
        self.itemStyle = itemStyle
        self.shimmerStyle = shimmerStyle
    }
}

/// A reactor row's appearance — Compose's `CometChatReactionListItemStyle`
/// (`CometChatReactionListItemStyle.kt:30-41`), v5's defaults.
public struct CometChatReactionListItemStyle: Equatable, Sendable {
    /// Carried, not applied — neither Android toolkit draws it (RL15).
    public var backgroundColor: Color?
    /// The name, or "You". Default `textPrimary`.
    public var titleTextColor: Color?
    /// Default `bodyMedium` — v5's (Compose says `bodyRegular`).
    public var titleTextStyle: Font?
    /// "Tap to remove". Default `textSecondary`.
    public var subtitleTextColor: Color?
    /// Default `caption1Regular`.
    public var subtitleTextStyle: Font?
    /// The emoji at the trailing edge. Default `textPrimary`.
    public var tailViewTextColor: Color?
    /// Default `heading2Regular`.
    public var tailViewTextStyle: Font?
    /// The 32 pt avatar — v5's `extendedPrimary500` with white `heading4Bold` initials.
    public var avatarStyle: AvatarStyle?
    /// The opt-in item separator (`hideSeparator: false`). Default `strokeLight` — the Kotlin
    /// toolkit's, which reads this property (Compose reads the outer one; RL15).
    public var separatorColor: Color?
    /// Default 1.
    public var separatorHeight: CGFloat?

    /// Creates a style; every `nil` property takes its default.
    public init(
        backgroundColor: Color? = nil,
        titleTextColor: Color? = nil,
        titleTextStyle: Font? = nil,
        subtitleTextColor: Color? = nil,
        subtitleTextStyle: Font? = nil,
        tailViewTextColor: Color? = nil,
        tailViewTextStyle: Font? = nil,
        avatarStyle: AvatarStyle? = nil,
        separatorColor: Color? = nil,
        separatorHeight: CGFloat? = nil
    ) {
        self.backgroundColor = backgroundColor
        self.titleTextColor = titleTextColor
        self.titleTextStyle = titleTextStyle
        self.subtitleTextColor = subtitleTextColor
        self.subtitleTextStyle = subtitleTextStyle
        self.tailViewTextColor = tailViewTextColor
        self.tailViewTextStyle = tailViewTextStyle
        self.avatarStyle = avatarStyle
        self.separatorColor = separatorColor
        self.separatorHeight = separatorHeight
    }
}

/// The loading shimmer's appearance — Compose's `CometChatReactionListShimmerStyle`, v5's
/// metrics (`ReactionListShimmer.swift:48-66`).
public struct CometChatReactionListShimmerStyle: Equatable, Sendable {
    /// Default 40.
    public var avatarSize: CGFloat?
    /// The name bar's height. Default 20.
    public var nameHeight: CGFloat?
    /// The trailing disc. Default 24.
    public var actionIconSize: CGFloat?
    /// The name bar's radius. Default 8.
    public var cornerRadius: CGFloat?
    /// The base. Default `background4`.
    public var shimmerColor1: Color?
    /// The band that sweeps over it. Default `background3`.
    public var shimmerColor2: Color?

    /// Creates a style; every `nil` property takes its default.
    public init(avatarSize: CGFloat? = nil, nameHeight: CGFloat? = nil, actionIconSize: CGFloat? = nil,
                cornerRadius: CGFloat? = nil, shimmerColor1: Color? = nil, shimmerColor2: Color? = nil) {
        self.avatarSize = avatarSize
        self.nameHeight = nameHeight
        self.actionIconSize = actionIconSize
        self.cornerRadius = cornerRadius
        self.shimmerColor1 = shimmerColor1
        self.shimmerColor2 = shimmerColor2
    }
}

// MARK: - Resolution

/// ``CometChatReactionListStyle`` with the theme applied — computed once per `body`. The four
/// inert properties are not resolved: nothing draws them.
package struct ResolvedReactionListStyle {
    public let backgroundColor: Color
    public let tabTextColor: Color
    public let tabTextActiveColor: Color
    public let tabTextStyle: Font
    public let tabActiveIndicatorColor: Color
    public let tabBackgroundColor: Color
    public let errorTextColor: Color
    public let errorTextStyle: Font
    public let separatorColor: Color
    public let separatorHeight: CGFloat
    public let item: ResolvedReactionListItemStyle
    public let shimmer: ResolvedReactionListShimmerStyle

    /// Resolves `s` against `theme`'s colours for `colorScheme`.
    public init(_ s: CometChatReactionListStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1
        tabTextColor = s.tabTextColor ?? c.textSecondary
        tabTextActiveColor = s.tabTextActiveColor ?? c.textHighlight
        tabTextStyle = s.tabTextStyle ?? t.bodyMedium
        tabActiveIndicatorColor = s.tabActiveIndicatorColor ?? c.primary
        tabBackgroundColor = s.tabBackgroundColor ?? .clear
        errorTextColor = s.errorTextColor ?? c.textSecondary
        errorTextStyle = s.errorTextStyle ?? t.bodyRegular
        separatorColor = s.separatorColor ?? c.strokeDefault
        separatorHeight = s.separatorHeight ?? ReactionListMetrics.separatorHeight
        item = ResolvedReactionListItemStyle(s.itemStyle ?? .init(), theme: theme, colorScheme: colorScheme)
        shimmer = ResolvedReactionListShimmerStyle(s.shimmerStyle ?? .init(), theme: theme, colorScheme: colorScheme)
    }
}

/// ``CometChatReactionListItemStyle`` with the theme applied.
package struct ResolvedReactionListItemStyle {
    public let titleTextColor: Color
    public let titleTextStyle: Font
    public let subtitleTextColor: Color
    public let subtitleTextStyle: Font
    public let tailViewTextColor: Color
    public let tailViewTextStyle: Font
    public let avatarSize: CGFloat
    public let avatarBackground: Color
    public let avatarTextColor: Color
    public let avatarFont: Font
    public let separatorColor: Color
    public let separatorHeight: CGFloat

    public init(_ s: CometChatReactionListItemStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        let t = theme.typography
        titleTextColor = s.titleTextColor ?? c.textPrimary
        titleTextStyle = s.titleTextStyle ?? t.bodyMedium
        subtitleTextColor = s.subtitleTextColor ?? c.textSecondary
        subtitleTextStyle = s.subtitleTextStyle ?? t.caption1Regular
        tailViewTextColor = s.tailViewTextColor ?? c.textPrimary
        tailViewTextStyle = s.tailViewTextStyle ?? t.heading2Regular
        let a = s.avatarStyle ?? .init()
        avatarSize = a.size ?? ReactionListMetrics.avatarSize
        avatarBackground = a.backgroundColor ?? c.avatarFallbackBackground
        avatarTextColor = a.textColor ?? c.avatarFallbackText
        avatarFont = a.font ?? t.heading4Bold
        separatorColor = s.separatorColor ?? c.strokeLight
        separatorHeight = s.separatorHeight ?? 1
    }
}

/// ``CometChatReactionListShimmerStyle`` with the theme applied.
package struct ResolvedReactionListShimmerStyle {
    public let avatarSize: CGFloat
    public let nameHeight: CGFloat
    public let actionIconSize: CGFloat
    public let cornerRadius: CGFloat
    public let shimmerColor1: Color
    public let shimmerColor2: Color

    public init(_ s: CometChatReactionListShimmerStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        avatarSize = s.avatarSize ?? 40
        nameHeight = s.nameHeight ?? 20
        actionIconSize = s.actionIconSize ?? 24
        cornerRadius = s.cornerRadius ?? 8
        shimmerColor1 = s.shimmerColor1 ?? c.background4
        shimmerColor2 = s.shimmerColor2 ?? c.background3
    }
}

// MARK: - Metrics

/// v5's reaction-list geometry (`CometChatReactionList.swift` @ 0ae93423b, `V5RL`). The theme has
/// no spacing tokens, so these are literals named after v5's.
public enum ReactionListMetrics {
    /// The strip's distance below the top (V5RL:215).
    public static let stripTopInset: CGFloat = 20
    /// The strip's height (V5RL:216).
    public static let stripHeight: CGFloat = 48
    /// Tabs per strip width — a tab is the strip ÷ 6 (V5RL:305-307).
    public static let tabsPerWidth: CGFloat = 6
    /// A tab label's side insets (V5CELL:80-81).
    public static let tabLabelInset: CGFloat = 8
    /// The active tab's bar (V5CELL:75).
    public static let indicatorHeight: CGFloat = 3
    /// The line under the strip (V5RL:218).
    public static let separatorHeight: CGFloat = 1
    /// The rows' side inset (V5RL:223-224).
    public static let tableInset: CGFloat = 4
    /// A row's vertical / horizontal margins (V5LI:110-113).
    public static let rowVerticalMargin: CGFloat = 12
    public static let rowHorizontalMargin: CGFloat = 16
    /// Avatar ↔ text ↔ tail (V5LI:29).
    public static let rowSpacing: CGFloat = 12
    /// Title ↔ subtitle (V5RL:389).
    public static let titleSpacing: CGFloat = 2
    /// The avatar (V5RL:386-387).
    public static let avatarSize: CGFloat = 32
    /// The opt-in item separator's insets — the Kotlin toolkit's (L-ROW:106-113).
    public static let itemSeparatorInset: CGFloat = 16
    /// The error text's side inset (V5RL:159-160).
    public static let errorInset: CGFloat = 16
    /// Shimmer rows (V5SHIM:13).
    public static let shimmerRows = 10
    /// One pass of the shimmer, in seconds (v5's).
    public static let shimmerDuration: Double = 0.9
}
