import SwiftUI
import CometChatCore

// Search's style — CometChatUI.md §3.
//
// SPARSE `Optional`, RESOLVED AT RENDER, never baked in at construction: a style that resolved
// itself in `init` would take whichever theme happened to be current, and the gallery could not
// render two themes at once.
//
// The full 77 properties are enumerated in surface.md §6.1 and §6.2 — Android's flat shape with
// its four sub-styles, because that is what the 75 XML attributes map onto one for one. This file
// grows with the branches: `search/pure-chips` adds the chip half, `search/pure-rows` the rows,
// `search/pure-screen` the headers, footers and state views.
//
// `CometChatSearchStyle` exists in BOTH this module and `CometChatUIKit`, exactly as
// `CometChatUsersStyle` does. Qualify in any file importing both.

/// The search screen's appearance. Every property is optional; `nil` means "take the theme's".
public struct CometChatSearchStyle: Equatable, Sendable {

    // MARK: Screen

    /// The results surface's background.
    public var backgroundColor: Color?

    // MARK: Chips (surface.md §6.1 — nine properties)

    /// An unselected chip's fill. v5's `backgroundColor03`.
    public var filterChipBackgroundColor: Color?
    /// A selected chip's fill — and, on the glass path, the material's **tint**.
    public var filterChipSelectedBackgroundColor: Color?
    /// A selected chip's 1 pt border. v5's `extendedPrimaryColor200`.
    public var filterChipSelectedBorderColor: Color?
    /// An unselected chip's label colour. v5's `textColorSecondary`.
    public var filterChipTextColor: Color?
    /// A selected chip's label colour. v5's `textColorHighlight`.
    public var filterChipSelectedTextColor: Color?
    /// An unselected chip's icon tint. v5's `iconColorSecondary`.
    public var filterChipIconTint: Color?
    /// A selected chip's icon tint. v5's `iconColorHighlight`.
    public var filterChipSelectedIconTint: Color?
    /// The capsule's radius. v5's 16.5, which is a pill at the chip's 33 pt height.
    public var filterChipCornerRadius: CGFloat?
    /// The rail's own background, on the **fallback** path only — the glass path's material owns
    /// it, as it does on every chrome surface in the Kit.
    public var filterChipRailBackgroundColor: Color?

    // MARK: Rows (surface.md §6.1 — conversation 8, message 9)

    /// A conversation row's title. v5's `listItemTitleTextColor`, `textColorPrimary`.
    public var conversationTitleTextColor: Color?
    /// A conversation row's subtitle. v5's `listItemSubTitleTextColor`, `textColorSecondary`.
    public var conversationSubtitleTextColor: Color?
    /// A conversation row's trailing date.
    public var conversationDateTextColor: Color?
    /// The unread badge's fill and label.
    public var badgeBackgroundColor: Color?
    public var badgeTextColor: Color?

    /// A message row's title. **Secondary**, not primary — that is v5's appearance, and getting
    /// it per-row rather than by mutating a shared object is register row S22.
    public var messageTitleTextColor: Color?
    /// A message row's subtitle.
    public var messageSubtitleTextColor: Color?
    /// A message row's trailing date.
    public var messageDateTextColor: Color?
    /// A link row's URL run. Rendered as plain text — it is not tappable (plan §7 D8).
    public var messageLinkTextColor: Color?
    /// The leading icon on an audio or document row.
    public var attachmentIconTint: Color?
    /// The filled circle behind an audio row's play glyph.
    public var attachmentIconBackgroundColor: Color?
    /// The scrim behind a media row's `+N` extra-count badge. v5's black at 45 %.
    public var mediaExtraCountScrimColor: Color?

    /// What a keyword match is painted in. Bold plus this colour, titles **and** subtitles —
    /// one implementation, where v5 had two and one of them never ran (register S23).
    public var highlightTextColor: Color?

    public init() {}
}

// MARK: - Resolved

/// The row half of the style, resolved once per `body`.
///
/// Rows are **content**, not chrome, so they keep v5's colours on both render paths and this
/// takes no `renderPath` (glass.md §1: a surface that scrolls with the results is not chrome).
struct ResolvedSearchRowStyle: Equatable {
    let conversationTitleTextColor: Color
    let conversationSubtitleTextColor: Color
    let conversationDateTextColor: Color
    let badgeBackgroundColor: Color
    let badgeTextColor: Color
    let messageTitleTextColor: Color
    let messageSubtitleTextColor: Color
    let messageDateTextColor: Color
    let messageLinkTextColor: Color
    let attachmentIconTint: Color
    let attachmentIconBackgroundColor: Color
    let mediaExtraCountScrimColor: Color
    let highlightTextColor: Color
    let avatarBackground: Color
    let avatarTextColor: Color
    let onlineColor: Color
    /// v5's `passwordGroupImageBackgroundColor`, `warningColor`. A private group takes
    /// `onlineColor`, v5's `privateGroupImageBackgroundColor`.
    let protectedGroupColor: Color
    let background: Color
    let typography: CometChatTypography
    /// The theme's palette, for shared elements that take tokens wholesale —
    /// `CometChatReceipts` is one.
    let colors: CometChatColorScheme

    init(style: CometChatSearchStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let colors = theme.colors(for: colorScheme)
        conversationTitleTextColor = style.conversationTitleTextColor ?? colors.textPrimary
        conversationSubtitleTextColor = style.conversationSubtitleTextColor ?? colors.textSecondary
        conversationDateTextColor = style.conversationDateTextColor ?? colors.textSecondary
        badgeBackgroundColor = style.badgeBackgroundColor ?? colors.primary
        badgeTextColor = style.badgeTextColor ?? colors.textWhite
        // SECONDARY, per row. v5 arrived here by mutating the view controller's shared title
        // colour when it built a text row, which left every later conversation title grey —
        // register S22, corrected.
        messageTitleTextColor = style.messageTitleTextColor ?? colors.textSecondary
        messageSubtitleTextColor = style.messageSubtitleTextColor ?? colors.textPrimary
        messageDateTextColor = style.messageDateTextColor ?? colors.textSecondary
        messageLinkTextColor = style.messageLinkTextColor ?? colors.textHighlight
        attachmentIconTint = style.attachmentIconTint ?? colors.iconTintSecondary
        attachmentIconBackgroundColor = style.attachmentIconBackgroundColor ?? colors.primary
        mediaExtraCountScrimColor = style.mediaExtraCountScrimColor ?? .black.opacity(0.45)
        highlightTextColor = style.highlightTextColor ?? colors.textHighlight
        avatarBackground = colors.avatarFallbackBackground   // v5 `CometChatSearch.avatarStyle`
        avatarTextColor = colors.avatarFallbackText
        onlineColor = colors.success
        protectedGroupColor = colors.warning
        background = style.backgroundColor ?? colors.background1
        typography = theme.typography
        self.colors = colors
    }
}

extension ResolvedScaffoldStyle {
    /// The same scaffold style on another page colour — how Search's `backgroundColor` reaches
    /// the scaffold's own surfaces (the state views' page), which `default(theme:…)` resolves
    /// from the theme alone. `nil` keeps the theme's.
    func replacingBackground(_ color: Color?) -> ResolvedScaffoldStyle {
        guard let color else { return self }
        return ResolvedScaffoldStyle(
            backgroundColor: color, titleColor: titleColor, titleFont: titleFont,
            toolbarSeparatorColor: toolbarSeparatorColor, showToolbarSeparator: showToolbarSeparator,
            searchBackgroundColor: searchBackgroundColor, searchTextColor: searchTextColor,
            searchPlaceholderColor: searchPlaceholderColor, searchCornerRadius: searchCornerRadius,
            emptyState: emptyState, errorState: errorState, shimmer: shimmer,
            chromeBackgroundIsMaterial: chromeBackgroundIsMaterial)
    }
}

/// The chip half of the style, resolved once per `body` against the theme and the render path.
///
/// Resolution takes the render path because on the glass path the rail and the chips are
/// material-owned while the rows, headers, footers and state views are style-owned on both paths
/// (glass.md §1). The gate is the Kit's single one, so Reduce Transparency and every iOS 18–25
/// device fall back to v5's opaque appearance in one place.
struct ResolvedSearchChipStyle: Equatable {
    let backgroundColor: Color
    let selectedBackgroundColor: Color
    let selectedBorderColor: Color
    let textColor: Color
    let selectedTextColor: Color
    let iconTint: Color
    let selectedIconTint: Color
    let cornerRadius: CGFloat
    let railBackgroundColor: Color
    let isMaterial: Bool

    init(style: CometChatSearchStyle, theme: CometChatTheme, colorScheme: ColorScheme,
         renderPath: RenderPath, reduceTransparency: Bool) {
        let colors = theme.colors(for: colorScheme)
        backgroundColor = style.filterChipBackgroundColor ?? colors.background3
        selectedBackgroundColor = style.filterChipSelectedBackgroundColor ?? colors.extendedPrimary100
        selectedBorderColor = style.filterChipSelectedBorderColor ?? colors.extendedPrimary200
        textColor = style.filterChipTextColor ?? colors.textSecondary
        selectedTextColor = style.filterChipSelectedTextColor ?? colors.textHighlight
        iconTint = style.filterChipIconTint ?? colors.iconTintSecondary
        selectedIconTint = style.filterChipSelectedIconTint ?? colors.iconTintHighlight
        cornerRadius = style.filterChipCornerRadius ?? SearchMetrics.chipRadius
        railBackgroundColor = style.filterChipRailBackgroundColor ?? colors.background1
        isMaterial = GlassRendering.isMaterial(renderPath: renderPath,
                                               reduceTransparency: reduceTransparency)
    }
}
