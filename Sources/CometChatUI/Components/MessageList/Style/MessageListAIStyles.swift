import SwiftUI
import CometChatCore

// The three pinned AI surfaces' styles (plan §2.3; states 32–34) — Compose's
// `CometChatAIConversationStarterStyle`, `CometChatAISmartRepliesStyle` and
// `CometChatAIConversationSummaryStyle`, field for field, sparse as every style here. A Compose
// `TextStyle` is a `Font`. The defaults are v5's (`AIConversationStarterStyle.swift`,
// `AISmartRepliesStyle.swift`, `AIConversationSummaryStyle.swift`, the cells and shimmers), not
// Compose's: appearance is v5's (plan §1).

/// The conversation starter (state 32) — Compose's `CometChatAIConversationStarterStyle`
/// (`CometChatAIConversationStarterStyle.kt:34-50`).
public struct CometChatAIConversationStarterStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    public var cornerRadius: CGFloat?
    public var strokeWidth: CGFloat?
    public var strokeColor: Color?
    /// 0 is no limit; above it the starters scroll inside it.
    public var maxHeight: CGFloat?
    public var itemBackgroundColor: Color?
    public var itemCornerRadius: CGFloat?
    public var itemStrokeWidth: CGFloat?
    public var itemStrokeColor: Color?
    public var itemTextColor: Color?
    /// Compose's `itemTextStyle`.
    public var itemFont: Font?
    public var errorStateTextColor: Color?
    /// Compose's `errorStateTextStyle`.
    public var errorStateFont: Font?
    public var shimmerBaseColor: Color?
    public var shimmerHighlightColor: Color?

    public init(backgroundColor: Color? = nil, cornerRadius: CGFloat? = nil, strokeWidth: CGFloat? = nil,
                strokeColor: Color? = nil, maxHeight: CGFloat? = nil, itemBackgroundColor: Color? = nil,
                itemCornerRadius: CGFloat? = nil, itemStrokeWidth: CGFloat? = nil, itemStrokeColor: Color? = nil,
                itemTextColor: Color? = nil, itemFont: Font? = nil, errorStateTextColor: Color? = nil,
                errorStateFont: Font? = nil, shimmerBaseColor: Color? = nil, shimmerHighlightColor: Color? = nil) {
        self.backgroundColor = backgroundColor; self.cornerRadius = cornerRadius
        self.strokeWidth = strokeWidth; self.strokeColor = strokeColor; self.maxHeight = maxHeight
        self.itemBackgroundColor = itemBackgroundColor; self.itemCornerRadius = itemCornerRadius
        self.itemStrokeWidth = itemStrokeWidth; self.itemStrokeColor = itemStrokeColor
        self.itemTextColor = itemTextColor; self.itemFont = itemFont
        self.errorStateTextColor = errorStateTextColor; self.errorStateFont = errorStateFont
        self.shimmerBaseColor = shimmerBaseColor; self.shimmerHighlightColor = shimmerHighlightColor
    }
}

package struct ResolvedAIConversationStarterStyle {
    public let backgroundColor: Color
    public let cornerRadius: CGFloat
    public let strokeWidth: CGFloat
    public let strokeColor: Color
    public let maxHeight: CGFloat
    public let itemBackgroundColor: Color
    public let itemCornerRadius: CGFloat
    public let itemStrokeWidth: CGFloat
    public let itemStrokeColor: Color
    public let itemTextColor: Color
    public let itemFont: Font
    public let errorStateTextColor: Color
    public let errorStateFont: Font
    public let shimmerBaseColor: Color
    public let shimmerHighlightColor: Color
    /// Whether the panel's own surface is Liquid Glass rather than the style's fill. The panels
    /// float over the rows (appearance spec §6.3 row 16), so the surface is chrome and follows
    /// Core's one gate — `GlassRendering.isMaterial(renderPath:reduceTransparency:)`: the `.glass`
    /// path, iOS 26 or later, Reduce Transparency off. The UIKit toolkit resolves the same field
    /// the same way (`ResolvedAIPanelStyle.panelIsMaterial`), so the two agree.
    ///
    /// Glass replaces a fill; it never adds a surface. A panel whose background resolves to
    /// `.clear` — v5's conversation starter, which has no container of its own
    /// (`CometChatAIConversationStarter.swift:72`, `:86`) — has nothing for the material to own
    /// and is never material.
    public let chromeBackgroundIsMaterial: Bool

    /// v5: a clear container (`CometChatAIConversationStarter.swift:72`, `:86`); each starter a
    /// `background1` pill, corner 15, border 0 in `strokeLight`, Body regular `textPrimary`
    /// (`AIConversationStarterStyle.swift:19-24`, `:185`); the shimmer v5's `background4` with a
    /// `background3` sweep (`CometChatShimmer.swift:13-14`).
    public init(_ s: CometChatAIConversationStarterStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath = .fallback, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        backgroundColor = s.backgroundColor ?? .clear
        // One gate, and only where there is a fill to replace (see `chromeBackgroundIsMaterial`).
        chromeBackgroundIsMaterial = backgroundColor != .clear
            && GlassRendering.isMaterial(renderPath: renderPath, reduceTransparency: reduceTransparency)
        cornerRadius = s.cornerRadius ?? 0
        strokeWidth = s.strokeWidth ?? 0
        strokeColor = s.strokeColor ?? .clear
        maxHeight = s.maxHeight ?? 0
        itemBackgroundColor = s.itemBackgroundColor ?? c.background1
        itemCornerRadius = s.itemCornerRadius ?? 15                    // v5 literal, not a token
        itemStrokeWidth = s.itemStrokeWidth ?? 0
        itemStrokeColor = s.itemStrokeColor ?? c.strokeLight
        itemTextColor = s.itemTextColor ?? c.textPrimary
        itemFont = s.itemFont ?? t.bodyRegular
        errorStateTextColor = s.errorStateTextColor ?? c.textSecondary
        errorStateFont = s.errorStateFont ?? t.bodyRegular
        shimmerBaseColor = s.shimmerBaseColor ?? c.background4
        shimmerHighlightColor = s.shimmerHighlightColor ?? c.background3
    }
}

/// The smart replies (state 33) — Compose's `CometChatAISmartRepliesStyle`
/// (`CometChatAISmartRepliesStyle.kt:38-57`).
public struct CometChatAISmartRepliesStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    public var cornerRadius: CGFloat?
    public var strokeWidth: CGFloat?
    public var strokeColor: Color?
    /// 0 is no limit; above it the replies scroll inside it.
    public var maxHeight: CGFloat?
    public var titleTextColor: Color?
    /// Compose's `titleTextStyle`.
    public var titleFont: Font?
    public var closeIconTint: Color?
    public var itemBackgroundColor: Color?
    public var itemCornerRadius: CGFloat?
    public var itemStrokeWidth: CGFloat?
    public var itemStrokeColor: Color?
    public var itemTextColor: Color?
    /// Compose's `itemTextStyle`.
    public var itemFont: Font?
    public var errorStateTextColor: Color?
    /// Compose's `errorStateTextStyle`.
    public var errorStateFont: Font?
    public var shimmerBaseColor: Color?
    public var shimmerHighlightColor: Color?

    public init(backgroundColor: Color? = nil, cornerRadius: CGFloat? = nil, strokeWidth: CGFloat? = nil,
                strokeColor: Color? = nil, maxHeight: CGFloat? = nil, titleTextColor: Color? = nil,
                titleFont: Font? = nil, closeIconTint: Color? = nil, itemBackgroundColor: Color? = nil,
                itemCornerRadius: CGFloat? = nil, itemStrokeWidth: CGFloat? = nil, itemStrokeColor: Color? = nil,
                itemTextColor: Color? = nil, itemFont: Font? = nil, errorStateTextColor: Color? = nil,
                errorStateFont: Font? = nil, shimmerBaseColor: Color? = nil, shimmerHighlightColor: Color? = nil) {
        self.backgroundColor = backgroundColor; self.cornerRadius = cornerRadius
        self.strokeWidth = strokeWidth; self.strokeColor = strokeColor; self.maxHeight = maxHeight
        self.titleTextColor = titleTextColor; self.titleFont = titleFont; self.closeIconTint = closeIconTint
        self.itemBackgroundColor = itemBackgroundColor; self.itemCornerRadius = itemCornerRadius
        self.itemStrokeWidth = itemStrokeWidth; self.itemStrokeColor = itemStrokeColor
        self.itemTextColor = itemTextColor; self.itemFont = itemFont
        self.errorStateTextColor = errorStateTextColor; self.errorStateFont = errorStateFont
        self.shimmerBaseColor = shimmerBaseColor; self.shimmerHighlightColor = shimmerHighlightColor
    }
}

package struct ResolvedAISmartRepliesStyle {
    public let backgroundColor: Color
    public let cornerRadius: CGFloat
    public let strokeWidth: CGFloat
    public let strokeColor: Color
    public let maxHeight: CGFloat
    public let titleTextColor: Color
    public let titleFont: Font
    public let closeIconTint: Color
    public let itemBackgroundColor: Color
    public let itemCornerRadius: CGFloat
    public let itemStrokeWidth: CGFloat
    public let itemStrokeColor: Color
    public let itemTextColor: Color
    public let itemFont: Font
    public let errorStateTextColor: Color
    public let errorStateFont: Font
    public let shimmerBaseColor: Color
    public let shimmerHighlightColor: Color
    /// v5's shadow round the panel — not styleable there or on Compose.
    public let shadowColor: Color
    /// Whether the panel's own surface is Liquid Glass rather than the style's fill. The panels
    /// float over the rows (appearance spec §6.3 row 16), so the surface is chrome and follows
    /// Core's one gate — `GlassRendering.isMaterial(renderPath:reduceTransparency:)`: the `.glass`
    /// path, iOS 26 or later, Reduce Transparency off. The UIKit toolkit resolves the same field
    /// the same way (`ResolvedAIPanelStyle.panelIsMaterial`), so the two agree.
    ///
    /// Glass replaces a fill; it never adds a surface. A panel whose background resolves to
    /// `.clear` — v5's conversation starter, which has no container of its own
    /// (`CometChatAIConversationStarter.swift:72`, `:86`) — has nothing for the material to own
    /// and is never material.
    public let chromeBackgroundIsMaterial: Bool

    /// v5's `AISmartRepliesStyle` (`AISmartRepliesStyle.swift:19-34`): a `background1` panel,
    /// corner `r4`, no border; the title Heading4 medium `textPrimary`; the ✕ in `iconTintPrimary`;
    /// each reply a `background1` row, 1 pt `strokeLight` border, corner `r2`
    /// (`CometChatAISmartReply.swift:231`), Body regular `textPrimary`.
    public init(_ s: CometChatAISmartRepliesStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath = .fallback, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1
        // One gate, and only where there is a fill to replace (see `chromeBackgroundIsMaterial`).
        chromeBackgroundIsMaterial = backgroundColor != .clear
            && GlassRendering.isMaterial(renderPath: renderPath, reduceTransparency: reduceTransparency)
        cornerRadius = s.cornerRadius ?? theme.shapes.large              // r4
        strokeWidth = s.strokeWidth ?? 0
        strokeColor = s.strokeColor ?? .clear
        maxHeight = s.maxHeight ?? 0
        titleTextColor = s.titleTextColor ?? c.textPrimary
        titleFont = s.titleFont ?? t.heading4Medium
        closeIconTint = s.closeIconTint ?? c.iconTintPrimary
        itemBackgroundColor = s.itemBackgroundColor ?? c.background1
        itemCornerRadius = s.itemCornerRadius ?? theme.shapes.small      // r2
        itemStrokeWidth = s.itemStrokeWidth ?? 1
        itemStrokeColor = s.itemStrokeColor ?? c.strokeLight
        itemTextColor = s.itemTextColor ?? c.textPrimary
        itemFont = s.itemFont ?? t.bodyRegular
        errorStateTextColor = s.errorStateTextColor ?? c.textSecondary
        errorStateFont = s.errorStateFont ?? t.bodyRegular
        shimmerBaseColor = s.shimmerBaseColor ?? c.background4
        shimmerHighlightColor = s.shimmerHighlightColor ?? c.background3
        shadowColor = MessageListAIMetrics.shadowColor(colorScheme)
    }
}

/// The conversation summary (state 34) — Compose's `CometChatAIConversationSummaryStyle`
/// (`CometChatAIConversationSummaryStyle.kt:38-57`).
public struct CometChatAIConversationSummaryStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    public var cornerRadius: CGFloat?
    public var strokeWidth: CGFloat?
    public var strokeColor: Color?
    /// 0 is no limit; above it the summary scrolls inside it.
    public var maxHeight: CGFloat?
    public var titleTextColor: Color?
    /// Compose's `titleTextStyle`.
    public var titleFont: Font?
    public var closeIconTint: Color?
    /// The card behind the summary text.
    public var itemBackgroundColor: Color?
    public var itemCornerRadius: CGFloat?
    public var itemStrokeWidth: CGFloat?
    public var itemStrokeColor: Color?
    public var itemTextColor: Color?
    /// Compose's `itemTextStyle`.
    public var itemFont: Font?
    public var errorStateTextColor: Color?
    /// Compose's `errorStateTextStyle`.
    public var errorStateFont: Font?
    public var shimmerBaseColor: Color?
    public var shimmerHighlightColor: Color?

    public init(backgroundColor: Color? = nil, cornerRadius: CGFloat? = nil, strokeWidth: CGFloat? = nil,
                strokeColor: Color? = nil, maxHeight: CGFloat? = nil, titleTextColor: Color? = nil,
                titleFont: Font? = nil, closeIconTint: Color? = nil, itemBackgroundColor: Color? = nil,
                itemCornerRadius: CGFloat? = nil, itemStrokeWidth: CGFloat? = nil, itemStrokeColor: Color? = nil,
                itemTextColor: Color? = nil, itemFont: Font? = nil, errorStateTextColor: Color? = nil,
                errorStateFont: Font? = nil, shimmerBaseColor: Color? = nil, shimmerHighlightColor: Color? = nil) {
        self.backgroundColor = backgroundColor; self.cornerRadius = cornerRadius
        self.strokeWidth = strokeWidth; self.strokeColor = strokeColor; self.maxHeight = maxHeight
        self.titleTextColor = titleTextColor; self.titleFont = titleFont; self.closeIconTint = closeIconTint
        self.itemBackgroundColor = itemBackgroundColor; self.itemCornerRadius = itemCornerRadius
        self.itemStrokeWidth = itemStrokeWidth; self.itemStrokeColor = itemStrokeColor
        self.itemTextColor = itemTextColor; self.itemFont = itemFont
        self.errorStateTextColor = errorStateTextColor; self.errorStateFont = errorStateFont
        self.shimmerBaseColor = shimmerBaseColor; self.shimmerHighlightColor = shimmerHighlightColor
    }
}

package struct ResolvedAIConversationSummaryStyle {
    public let backgroundColor: Color
    public let cornerRadius: CGFloat
    public let strokeWidth: CGFloat
    public let strokeColor: Color
    public let maxHeight: CGFloat
    public let titleTextColor: Color
    public let titleFont: Font
    public let closeIconTint: Color
    public let itemBackgroundColor: Color
    public let itemCornerRadius: CGFloat
    public let itemStrokeWidth: CGFloat
    public let itemStrokeColor: Color
    public let itemTextColor: Color
    public let itemFont: Font
    public let errorStateTextColor: Color
    public let errorStateFont: Font
    public let shimmerBaseColor: Color
    public let shimmerHighlightColor: Color
    /// v5's shadow round the panel — not styleable there or on Compose.
    public let shadowColor: Color
    /// Whether the panel's own surface is Liquid Glass rather than the style's fill. The panels
    /// float over the rows (appearance spec §6.3 row 16), so the surface is chrome and follows
    /// Core's one gate — `GlassRendering.isMaterial(renderPath:reduceTransparency:)`: the `.glass`
    /// path, iOS 26 or later, Reduce Transparency off. The UIKit toolkit resolves the same field
    /// the same way (`ResolvedAIPanelStyle.panelIsMaterial`), so the two agree.
    ///
    /// Glass replaces a fill; it never adds a surface. A panel whose background resolves to
    /// `.clear` — v5's conversation starter, which has no container of its own
    /// (`CometChatAIConversationStarter.swift:72`, `:86`) — has nothing for the material to own
    /// and is never material.
    public let chromeBackgroundIsMaterial: Bool

    /// v5's `AIConversationSummaryStyle` (`AIConversationSummaryStyle.swift:19-30`): a
    /// `background1` panel, corner `r2`, no border; the title Heading4 medium `textPrimary`; the ✕
    /// in `iconTintPrimary`; the summary Body regular `textPrimary` straight on the panel — v5 has
    /// no inner card, so the item's fill and border are clear.
    public init(_ s: CometChatAIConversationSummaryStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath = .fallback, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1
        // One gate, and only where there is a fill to replace (see `chromeBackgroundIsMaterial`).
        chromeBackgroundIsMaterial = backgroundColor != .clear
            && GlassRendering.isMaterial(renderPath: renderPath, reduceTransparency: reduceTransparency)
        cornerRadius = s.cornerRadius ?? theme.shapes.small              // r2
        strokeWidth = s.strokeWidth ?? 0
        strokeColor = s.strokeColor ?? .clear
        maxHeight = s.maxHeight ?? 0
        titleTextColor = s.titleTextColor ?? c.textPrimary
        titleFont = s.titleFont ?? t.heading4Medium
        closeIconTint = s.closeIconTint ?? c.iconTintPrimary
        itemBackgroundColor = s.itemBackgroundColor ?? .clear
        itemCornerRadius = s.itemCornerRadius ?? 0
        itemStrokeWidth = s.itemStrokeWidth ?? 0
        itemStrokeColor = s.itemStrokeColor ?? .clear
        itemTextColor = s.itemTextColor ?? c.textPrimary
        itemFont = s.itemFont ?? t.bodyRegular
        errorStateTextColor = s.errorStateTextColor ?? c.textSecondary
        errorStateFont = s.errorStateFont ?? t.bodyRegular
        shimmerBaseColor = s.shimmerBaseColor ?? c.background4
        shimmerHighlightColor = s.shimmerHighlightColor ?? c.background3
        shadowColor = MessageListAIMetrics.shadowColor(colorScheme)
    }
}
