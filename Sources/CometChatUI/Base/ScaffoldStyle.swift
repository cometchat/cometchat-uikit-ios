import SwiftUI

// The scaffold's OWN resolved style.
//
// It previously took a `ResolvedConversationsStyle`, which was tolerable while
// the scaffold lived inside Conversations and wrong the moment it became the
// shared base for six list screens: `CometChatUsers` would have had to build a
// *conversations* style to render a users list.
//
// Each component's resolved style now CONTAINS one of these.

public struct ResolvedScaffoldStyle {
    public let backgroundColor: Color
    public let titleColor: Color
    public let titleFont: Font
    public let toolbarSeparatorColor: Color
    public let showToolbarSeparator: Bool
    public let searchBackgroundColor: Color
    public let searchTextColor: Color
    public let searchPlaceholderColor: Color
    public let searchCornerRadius: CGFloat
    public let emptyState: ResolvedStateViewStyle
    public let errorState: ResolvedStateViewStyle
    public let shimmer: ResolvedShimmerStyle
    /// True when a navigation surface's background is decided by the glass
    /// material rather than by the style (plan §6.3b).
    public let chromeBackgroundIsMaterial: Bool
    /// The selection bar's parts. `nil` is the theme's (`ResolvedSelectionBarStyle.default`).
    public let selectionBar: ResolvedSelectionBarStyle?

    public init(backgroundColor: Color, titleColor: Color, titleFont: Font,
                toolbarSeparatorColor: Color, showToolbarSeparator: Bool,
                searchBackgroundColor: Color, searchTextColor: Color,
                searchPlaceholderColor: Color, searchCornerRadius: CGFloat,
                emptyState: ResolvedStateViewStyle, errorState: ResolvedStateViewStyle,
                shimmer: ResolvedShimmerStyle, chromeBackgroundIsMaterial: Bool,
                selectionBar: ResolvedSelectionBarStyle? = nil) {
        self.backgroundColor = backgroundColor; self.titleColor = titleColor
        self.titleFont = titleFont; self.toolbarSeparatorColor = toolbarSeparatorColor
        self.showToolbarSeparator = showToolbarSeparator
        self.searchBackgroundColor = searchBackgroundColor
        self.searchTextColor = searchTextColor
        self.searchPlaceholderColor = searchPlaceholderColor
        self.searchCornerRadius = searchCornerRadius
        self.emptyState = emptyState; self.errorState = errorState
        self.shimmer = shimmer; self.chromeBackgroundIsMaterial = chromeBackgroundIsMaterial
        self.selectionBar = selectionBar
    }

    /// Resolved straight from the theme — what a component with no scaffold
    /// overrides gets, and what the scaffold's own previews use.
    /// - Parameter reduceTransparency: defaulted, so no existing call site changes — the
    ///   create-poll fix's shape (`CometChatCreatePollStyle.swift:363`, merged at 2257aeb4f).
    ///   A view feeds it from `@Environment(\.accessibilityReduceTransparency)`.
    public static func `default`(theme: CometChatTheme, colorScheme: ColorScheme,
                                 renderPath: RenderPath,
                                 reduceTransparency: Bool = false) -> ResolvedScaffoldStyle {
        let c = theme.colors(for: colorScheme), t = theme.typography
        return .init(
            backgroundColor: c.background1, titleColor: c.textPrimary, titleFont: t.heading2Bold,
            toolbarSeparatorColor: c.strokeLight, showToolbarSeparator: renderPath == .fallback,
            searchBackgroundColor: c.background3, searchTextColor: c.textPrimary,
            searchPlaceholderColor: c.textTertiary, searchCornerRadius: theme.shapes.extraLarge,
            emptyState: ResolvedStateViewStyle(StateViewStyle(), theme: theme, colorScheme: colorScheme),
            errorState: ResolvedStateViewStyle(StateViewStyle(), theme: theme, colorScheme: colorScheme),
            shimmer: ResolvedShimmerStyle(surface: c.background3, avatarSize: 48),
            // One gate, as the glass rules require: `.glass` alone is not material — iOS 26
            // and Reduce Transparency off are the other two conditions (glass.md §1.1, G27).
            // Gate only: the flag keeps its meaning, which the message list reads to decide
            // whether its own background goes clear (list plan D7).
            chromeBackgroundIsMaterial: GlassRendering.isMaterial(
                renderPath: renderPath, reduceTransparency: reduceTransparency))
    }
}

/// The selection bar: the discard ✕ with the number selected beside it, leading, and the submit ✓,
/// trailing — v5's (`CometChatUsers.updateNavigationBarTitleWithCount`, V5:121–143: one button
/// titled with the count, `Heading4.bold` in `textColorPrimary`, the ✕ in `iconColorPrimary`) and
/// Android's (`CometChatToolbar`: the count right after the discard icon, both in the primary
/// text / icon colours). The title stays: the count is never the title, and the ✕ takes the back
/// button's place.
public struct ResolvedSelectionBarStyle {
    public let discardIcon: Image
    /// v5's `iconColorPrimary` and Android's `iconTintPrimary` unless set.
    public let discardIconTint: Color
    public let submitIcon: Image
    /// `nil` takes the bar items' tint.
    public let submitIconTint: Color?
    public let countTextColor: Color
    public let countTextFont: Font

    public init(discardIcon: Image? = nil, discardIconTint: Color? = nil,
                submitIcon: Image? = nil, submitIconTint: Color? = nil,
                countTextColor: Color?, countTextFont: Font?,
                theme: CometChatTheme, colorScheme: ColorScheme) {
        self.discardIcon = discardIcon ?? Image(systemName: "xmark")
        self.discardIconTint = discardIconTint ?? theme.colors(for: colorScheme).iconTintPrimary
        self.submitIcon = submitIcon ?? Image(systemName: "checkmark")
        self.submitIconTint = submitIconTint
        self.countTextColor = countTextColor ?? theme.colors(for: colorScheme).textPrimary
        self.countTextFont = countTextFont ?? theme.typography.heading4Bold
    }

    public static func `default`(theme: CometChatTheme, colorScheme: ColorScheme) -> ResolvedSelectionBarStyle {
        .init(countTextColor: nil, countTextFont: nil, theme: theme, colorScheme: colorScheme)
    }
}

/// The shimmer needs a surface and an avatar size — not a whole item style.
public struct ResolvedShimmerStyle {
    public let surface: Color
    public let avatarSize: CGFloat
    public init(surface: Color, avatarSize: CGFloat) {
        self.surface = surface; self.avatarSize = avatarSize
    }
}
