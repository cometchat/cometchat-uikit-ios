import SwiftUI
import CometChatCore

/// The AI assistant chat history's style — **Compose's 21 properties, Compose's names**
/// (`CometChatAIAssistantChatHistoryStyle.kt`, CS `:24-54`), each defaulting to **iOS v5's**
/// value (`AiAssistantChatHistoryStyle`, the visible defaults in
/// `CometChatAIAssistanceChatHistory.swift`) mapped to v6 tokens. Sparse — resolved at render,
/// so two themes render side by side.
///
/// The `chatHistoryHeader*` four drive the system navigation bar — v5's chrome (plan D1): the
/// title colour, font and bar fill apply on the **fallback** path only; on Liquid Glass the bar
/// is the system's. The close glyph and its tint apply on both. The four `deleteOption*`
/// properties style the Delete action; the context menu is a system presentation that draws its
/// own text, so the text colour and font reach the trailing swipe only (android-bugs.md N6).
public struct CometChatAIAssistantChatHistoryStyle: Equatable, Sendable {
    // Screen
    /// Default `background1` (v5 `backgroundColor`, `backgroundColor01`). Android's is
    /// `background3` — the look is v5's.
    public var chatHistoryBackgroundColor: Color?
    // The bar — v5's large title and close item
    /// The bar's fill, fallback path only. Default: the system's.
    public var chatHistoryHeaderBackgroundColor: Color?
    /// The large title's colour, fallback path only. Default `textPrimary` (v5 `headerTitleTextColor`).
    public var chatHistoryHeaderTextColor: Color?
    /// The large title's font, fallback path only. Default: the system's large title (v5 sets
    /// `Heading1.regular` on `largeTitleTextAttributes`).
    public var chatHistoryHeaderTextStyle: Font?
    /// Default `xmark` (v5 `closeBarButtonItem`).
    public var chatHistoryHeaderCloseIcon: Image?
    /// Default `neutral800` (v5 `closeIconColor`).
    public var chatHistoryHeaderCloseIconTint: Color?
    // The New Chat row
    /// Default clear over the page (v5's row has no fill).
    public var newChatBackgroundColor: Color?
    /// Default `textPrimary`.
    public var newChatTextColor: Color?
    /// Default `buttonRegular`.
    public var newChatTextStyle: Font?
    /// Default `plus` (v5's SF symbol).
    public var newChatIcon: Image?
    /// Default `iconTintSecondary` (v5's visible glyph).
    public var newChatIconTint: Color?
    // The date header
    /// Default: the page's colour, so a pinned header hides the rows beneath it.
    public var dateSeparatorBackgroundColor: Color?
    /// Default `textTertiary`.
    public var dateSeparatorTextColor: Color?
    /// Default `caption1Medium`.
    public var dateSeparatorTextStyle: Font?
    // The row
    /// Default clear.
    public var itemBackgroundColor: Color?
    /// Default `textPrimary` (v5 `itemTextColor`, `neutralColor900`).
    public var itemTextColor: Color?
    /// Default `bodyRegular`.
    public var itemTextStyle: Font?
    // The Delete option
    /// Default `trash`.
    public var deleteOptionIcon: Image?
    /// The swipe action's fill. Default `error`.
    public var deleteOptionIconTint: Color?
    /// The swipe action's title colour. Default `textWhite`.
    public var deleteOptionTextColor: Color?
    /// The swipe action's title font. Default `bodyRegular`.
    public var deleteOptionTextStyle: Font?

    public init() {}
}

/// Resolved once per body (`s.x ?? theme.y`). Takes the render path and Reduce Transparency
/// because the bar's styling depends on whether the bar is Liquid Glass — one gate,
/// ``GlassRendering/isMaterial(renderPath:reduceTransparency:)``.
public struct ResolvedAIAssistantChatHistoryStyle {
    public let scaffold: ResolvedScaffoldStyle
    public let backgroundColor: Color
    public let headerBackgroundColor: Color?
    public let headerTextColor: Color
    public let headerTextFont: Font?
    public let closeIcon: Image
    public let closeIconTint: Color
    public let newChatBackgroundColor: Color
    public let newChatTextColor: Color
    public let newChatTextFont: Font
    public let newChatIcon: Image
    public let newChatIconTint: Color
    public let dateSeparatorBackgroundColor: Color
    public let dateSeparatorTextColor: Color
    public let dateSeparatorTextFont: Font
    public let itemBackgroundColor: Color
    public let itemTextColor: Color
    public let itemTextFont: Font
    public let deleteOptionIcon: Image
    public let deleteOptionIconTint: Color
    public let deleteOptionTextColor: Color
    public let deleteOptionTextFont: Font
    /// v5's `StateView` look for the empty and error states.
    public let emptyState: ResolvedStateViewStyle
    public let errorState: ResolvedStateViewStyle
    /// v5's shimmer bars, `background3`.
    public let shimmerSurface: Color
    /// v5's 1-pt separator at the top of the content, `strokeDefault` (V5 `:208-215`).
    public let separatorColor: Color
    /// True on Liquid Glass: the bar is the system's, and the title styling steps aside.
    public let chromeBackgroundIsMaterial: Bool

    public init(_ s: CometChatAIAssistantChatHistoryStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        chromeBackgroundIsMaterial = GlassRendering.isMaterial(renderPath: renderPath,
                                                               reduceTransparency: reduceTransparency)
        backgroundColor = s.chatHistoryBackgroundColor ?? c.background1            // V5S backgroundColor
        headerBackgroundColor = s.chatHistoryHeaderBackgroundColor
        headerTextColor = s.chatHistoryHeaderTextColor ?? c.textPrimary            // V5S headerTitleTextColor
        headerTextFont = s.chatHistoryHeaderTextStyle
        closeIcon = s.chatHistoryHeaderCloseIcon ?? Image(systemName: "xmark")    // V5 :119
        closeIconTint = s.chatHistoryHeaderCloseIconTint ?? c.neutral800          // V5S closeIconColor
        newChatBackgroundColor = s.newChatBackgroundColor ?? .clear
        newChatTextColor = s.newChatTextColor ?? c.textPrimary                     // V5 :47
        newChatTextFont = s.newChatTextStyle ?? t.buttonRegular                    // V5 :45
        newChatIcon = s.newChatIcon ?? Image(systemName: "plus")                  // V5 :34
        newChatIconTint = s.newChatIconTint ?? c.iconTintSecondary                 // V5 :35
        // The page's colour, not clear: the header pins over the rows (Kotlin's own fallback is a
        // solid `background3`, K `:358-363`), and over the page it reads as v5's clear header.
        dateSeparatorBackgroundColor = s.dateSeparatorBackgroundColor ?? backgroundColor
        dateSeparatorTextColor = s.dateSeparatorTextColor ?? c.textTertiary        // V5 :480
        dateSeparatorTextFont = s.dateSeparatorTextStyle ?? t.caption1Medium       // V5 :479
        itemBackgroundColor = s.itemBackgroundColor ?? .clear                      // V5C :36
        itemTextColor = s.itemTextColor ?? c.textPrimary                           // V5C :17
        itemTextFont = s.itemTextStyle ?? t.bodyRegular                            // V5C :16
        deleteOptionIcon = s.deleteOptionIcon ?? Image(systemName: "trash")
        deleteOptionIconTint = s.deleteOptionIconTint ?? c.error                   // CS deleteOptionIconTint
        deleteOptionTextColor = s.deleteOptionTextColor ?? c.textWhite
        deleteOptionTextFont = s.deleteOptionTextStyle ?? t.bodyRegular
        // v5's state looks (V5 `:181-196`, V5S `:20-29`). v5's error subtitle colour,
        // `errorColor100` (#F9EAEF), has no v6 token and is unreadable on the page — v5 never
        // showed a subtitle there; Android's is shown, in `textSecondary` (android-bugs.md N7).
        emptyState = ResolvedStateViewStyle(
            StateViewStyle(titleColor: c.neutral600, titleFont: t.bodyRegular,
                           subtitleColor: c.neutral400, subtitleFont: t.caption1Regular),
            theme: theme, colorScheme: colorScheme)
        errorState = ResolvedStateViewStyle(
            StateViewStyle(titleColor: c.error, titleFont: t.bodyMedium,
                           subtitleColor: c.textSecondary, subtitleFont: t.caption1Regular),
            theme: theme, colorScheme: colorScheme)
        shimmerSurface = c.background3                                             // V5SH :13
        separatorColor = c.strokeDefault
        scaffold = ResolvedScaffoldStyle(
            backgroundColor: backgroundColor, titleColor: headerTextColor, titleFont: t.heading1Regular,
            toolbarSeparatorColor: c.strokeLight, showToolbarSeparator: false,
            searchBackgroundColor: c.background3, searchTextColor: c.textPrimary,
            searchPlaceholderColor: c.textTertiary, searchCornerRadius: theme.shapes.extraLarge,
            emptyState: emptyState, errorState: errorState,
            shimmer: ResolvedShimmerStyle(surface: shimmerSurface, avatarSize: 0),
            chromeBackgroundIsMaterial: chromeBackgroundIsMaterial)
    }
}
