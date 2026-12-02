import SwiftUI

// Sparse overrides resolved at render (plan §6.3): every property Optional,
// so a style carries only deliberate changes and theme changes still flow
// through everything it didn't touch.

public struct CometChatConversationsStyle: Equatable, Sendable {
    // Container
    public var backgroundColor: Color?
    public var cornerRadius: CGFloat?
    // Toolbar
    public var titleColor: Color?
    public var titleFont: Font?
    public var toolbarSeparatorColor: Color?
    public var showToolbarSeparator: Bool?
    // Search
    public var searchBackgroundColor: Color?
    public var searchTextColor: Color?
    public var searchPlaceholderColor: Color?
    public var searchCornerRadius: CGFloat?
    // Nested
    // MARK: - The rest of Compose's surface (G17)
    //
    // Compose's `CometChatConversationsStyle` carries 52 properties; v6 carried 13. These are
    // the ones a component with Android's surface must accept, whether or not the system draws
    // the thing they style — a style that silently drops a property is worse than one that
    // documents where it lands.

    /// The component's border, which Compose draws around the whole screen.
    public var strokeColor: Color?
    public var strokeWidth: CGFloat?
    /// The toolbar's separator height — the colour and visibility were already here.
    public var toolbarSeparatorHeight: CGFloat?
    /// The back affordance. **Not drawn by the Kit** under plan D1: the bar is the system's,
    /// so the glyph is the system chevron. Accepted so Android's surface is complete and an
    /// integrator's value is not silently dropped; documented as having no effect on iOS.
    public var backIcon: Image?
    public var backIconTint: Color?
    /// The row separator, forwarded to the item style when that is left unset (D11).
    public var separatorColor: Color?
    public var separatorHeight: CGFloat?
    /// The search field's own surfaces. Under D1 and D3 the field is the navigation bar's and
    /// the system styles it; these are accepted and documented, as `backIcon` is.
    public var searchTextFont: Font?
    public var searchPlaceholderFont: Font?
    public var searchStartIcon: Image?
    public var searchStartIconTint: Color?
    public var searchEndIcon: Image?
    public var searchEndIconTint: Color?
    public var searchStrokeColor: Color?
    public var searchStrokeWidth: CGFloat?
    /// The selection toolbar's two buttons and its count — toolbar items, so the icons are
    /// honoured and the system decides their placement (glass.md CG5).
    public var discardSelectionIcon: Image?
    public var discardSelectionIconTint: Color?
    public var submitSelectionIcon: Image?
    public var submitSelectionIconTint: Color?
    public var selectionCountTextColor: Color?
    public var selectionCountTextFont: Font?
    /// The Delete option in the swipe actions and the context menu. The system draws both
    /// (glass.md CG6–CG8), so the icon and the destructive role are what reach it.
    public var deleteOptionIcon: Image?
    public var deleteOptionIconTint: Color?
    public var deleteOptionTextColor: Color?
    public var deleteOptionTextFont: Font?
    /// Compose's `emptyStateIcon` / `errorStateIcon`, which the state views draw.
    public var emptyStateIcon: Image?
    public var errorStateIcon: Image?
    /// Compose's `loadingStateStyle` — the shimmer's surface colour.
    public var loadingStateSurfaceColor: Color?
    /// Compose's `popupMenuStyle` and `dialogStyle`. Both surfaces are the system's on iOS —
    /// a `Menu` and an `.alert` — which the master plan leaves to Cupertino, so these carry
    /// Android's surface and style nothing. `PopupMenuStyle` says the same where it is declared.
    public var popupMenuStyle: PopupMenuStyle?
    public var dialogStyle: PopupMenuStyle?
    /// Compose's `mentionStyle`: how a mention of someone else reads in a row's preview — the
    /// `.conversationTag` runs the formatter chain marks. A mention of the logged-in user, and
    /// mention-all, keep v5's `warning` pair. Unset: v5's `primary` over 20 % of it.
    public var mentionTextColor: Color?
    public var mentionBackgroundColor: Color?

    public var itemStyle: ConversationListItemStyle?
    public var emptyStateStyle: StateViewStyle?
    public var errorStateStyle: StateViewStyle?

    public init() {}
    public init(titleColor: Color? = nil, itemStyle: ConversationListItemStyle? = nil) {
        self.titleColor = titleColor; self.itemStyle = itemStyle
    }
}

// MARK: - Resolution

/// Resolved once per body so call sites never repeat `??` chains.
/// Takes `renderPath` because glass changes what a style can reach (plan §6.3b):
/// on the glass path a navigation surface's `backgroundColor` is ignored — the
/// material decides — while on fallback it applies.

package struct ResolvedConversationsStyle {
    /// The scaffold's slice — passed straight to `CometChatListScaffold`, so the
    /// base component never sees a conversations-shaped type.
    public let scaffold: ResolvedScaffoldStyle
    public let backgroundColor: Color
    public let cornerRadius: CGFloat
    public let titleColor: Color
    public let titleFont: Font
    public let toolbarSeparatorColor: Color
    public let showToolbarSeparator: Bool
    public let searchBackgroundColor: Color
    public let searchTextColor: Color
    public let searchPlaceholderColor: Color
    public let searchCornerRadius: CGFloat
    public let item: ResolvedListItemStyle
    public let emptyState: ResolvedStateViewStyle
    public let errorState: ResolvedStateViewStyle
    /// True when a navigation surface's background colour is decided by the
    /// material rather than by the style.
    public let chromeBackgroundIsMaterial: Bool

    /// - Parameter reduceTransparency: defaulted, so no existing call site changes (G27).
    public init(_ s: CometChatConversationsStyle, theme: CometChatTheme,
                colorScheme: ColorScheme, renderPath: RenderPath,
                reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme)
        let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1
        cornerRadius = s.cornerRadius ?? 0
        titleColor = s.titleColor ?? c.textPrimary
        titleFont = s.titleFont ?? t.heading2Bold
        toolbarSeparatorColor = s.toolbarSeparatorColor ?? c.strokeLight
        showToolbarSeparator = s.showToolbarSeparator ?? (renderPath == .fallback)
        searchBackgroundColor = s.searchBackgroundColor ?? c.background3
        searchTextColor = s.searchTextColor ?? c.textPrimary
        searchPlaceholderColor = s.searchPlaceholderColor ?? c.textTertiary
        searchCornerRadius = s.searchCornerRadius ?? theme.shapes.extraLarge
        // The row separator can be set on the component as well as on the item style, because
        // Android exposes it in both places (CS `separatorColor`/`separatorHeight` and
        // `CometChatConversationListItemStyle`'s). The item style wins when both are set — the
        // nearer declaration is the more specific one.
        var itemStyle = s.itemStyle ?? .init()
        if itemStyle.separatorColor == nil { itemStyle.separatorColor = s.separatorColor }
        if itemStyle.separatorHeight == nil { itemStyle.separatorHeight = s.separatorHeight }
        item = ResolvedListItemStyle(itemStyle, theme: theme, colorScheme: colorScheme,
                                     mentionTextColor: s.mentionTextColor,
                                     mentionBackgroundColor: s.mentionBackgroundColor)
        emptyState = ResolvedStateViewStyle(s.emptyStateStyle ?? .init(), theme: theme, colorScheme: colorScheme)
        errorState = ResolvedStateViewStyle(s.errorStateStyle ?? .init(), theme: theme, colorScheme: colorScheme)
        chromeBackgroundIsMaterial = GlassRendering.isMaterial(
            renderPath: renderPath, reduceTransparency: reduceTransparency)
        scaffold = ResolvedScaffoldStyle(
            backgroundColor: backgroundColor, titleColor: titleColor, titleFont: titleFont,
            toolbarSeparatorColor: toolbarSeparatorColor, showToolbarSeparator: showToolbarSeparator,
            searchBackgroundColor: searchBackgroundColor, searchTextColor: searchTextColor,
            searchPlaceholderColor: searchPlaceholderColor, searchCornerRadius: searchCornerRadius,
            emptyState: emptyState, errorState: errorState,
            shimmer: ResolvedShimmerStyle(surface: s.loadingStateSurfaceColor ?? c.background3,
                                          avatarSize: item.avatarSize),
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
