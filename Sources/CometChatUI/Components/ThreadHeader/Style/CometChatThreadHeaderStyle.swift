import SwiftUI

// Sparse overrides resolved at render: every property Optional, so a style carries only deliberate
// changes and the theme flows through the rest.
//
// Compose's nine properties under Compose's names (`CometChatThreadHeaderStyle.kt:52-67` at
// fd4ae7b16), plus v5's two bell tints (`ThreadedMessageHeaderStyle.swift:28-31`). Defaults are
// v5's look (threadheader/CometChatUI.md §1): `background3`, a filled `extendedPrimary100` bar,
// `bodyRegular` 14 in `textSecondary` (not Compose's `caption1Medium`), the bell `iconTintPrimary`
// / `iconTintHighlight`. **Two fields are inert, as in Compose** (android-bugs.md TH-A3): Compose
// passes no style to the parent's bubble, so the bubble styles are declared and never read.

/// The thread header's appearance — Compose's `CometChatThreadHeaderStyle`, with v5's two bell tints.
public struct CometChatThreadHeaderStyle: Equatable, Sendable {
    /// The strip's background. Default `background3`.
    public var backgroundColor: Color?
    /// The strip's border colour, drawn when ``strokeWidth`` is above 0. Default clear.
    public var strokeColor: Color?
    /// The strip's border width. Default 0 — no border.
    public var strokeWidth: CGFloat?
    /// The strip's corner radius. Default 0.
    public var cornerRadius: CGFloat?
    /// The reply-count bar's fill. Default `extendedPrimary100`.
    public var replyCountBackgroundColor: Color?
    /// The reply count's colour. Default `textSecondary`.
    public var replyCountTextColor: Color?
    /// The reply count's font. Default `bodyRegular` — v5's (Compose's is `caption1Medium`).
    public var replyCountTextStyle: Font?
    /// Declared, **not applied** — Compose never hands it to the parent's bubble (TH-A3). Style the
    /// parent through `bubbleFactories` instead.
    public var incomingMessageBubbleStyle: MessageBubbleStyle?
    /// Declared, **not applied** — as ``incomingMessageBubbleStyle`` (TH-A3).
    public var outgoingMessageBubbleStyle: MessageBubbleStyle?
    /// The bell while the thread is not followed. Default `iconTintPrimary` — v5's.
    public var threadSubscriptionTintColor: Color?
    /// The bell while the thread is followed. Default `iconTintHighlight` — v5's.
    public var threadSubscriptionSelectedTintColor: Color?

    /// Creates a style; every `nil` property takes its default.
    public init(
        backgroundColor: Color? = nil,
        strokeColor: Color? = nil,
        strokeWidth: CGFloat? = nil,
        cornerRadius: CGFloat? = nil,
        replyCountBackgroundColor: Color? = nil,
        replyCountTextColor: Color? = nil,
        replyCountTextStyle: Font? = nil,
        incomingMessageBubbleStyle: MessageBubbleStyle? = nil,
        outgoingMessageBubbleStyle: MessageBubbleStyle? = nil,
        threadSubscriptionTintColor: Color? = nil,
        threadSubscriptionSelectedTintColor: Color? = nil
    ) {
        self.backgroundColor = backgroundColor
        self.strokeColor = strokeColor
        self.strokeWidth = strokeWidth
        self.cornerRadius = cornerRadius
        self.replyCountBackgroundColor = replyCountBackgroundColor
        self.replyCountTextColor = replyCountTextColor
        self.replyCountTextStyle = replyCountTextStyle
        self.incomingMessageBubbleStyle = incomingMessageBubbleStyle
        self.outgoingMessageBubbleStyle = outgoingMessageBubbleStyle
        self.threadSubscriptionTintColor = threadSubscriptionTintColor
        self.threadSubscriptionSelectedTintColor = threadSubscriptionSelectedTintColor
    }
}

// MARK: - Resolution

/// ``CometChatThreadHeaderStyle`` with the theme applied — computed once per `body`. Only what the
/// strip draws is resolved; the two bubble styles have no field here, which is what makes them inert.
struct ResolvedThreadHeaderStyle {
    let backgroundColor: Color
    let strokeColor: Color
    let strokeWidth: CGFloat
    let cornerRadius: CGFloat
    let replyCountBackgroundColor: Color
    let replyCountTextColor: Color
    let replyCountTextStyle: Font
    let threadSubscriptionTintColor: Color
    let threadSubscriptionSelectedTintColor: Color

    init(_ s: CometChatThreadHeaderStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        backgroundColor = s.backgroundColor ?? c.background3
        strokeColor = s.strokeColor ?? .clear
        strokeWidth = s.strokeWidth ?? 0
        cornerRadius = s.cornerRadius ?? 0
        replyCountBackgroundColor = s.replyCountBackgroundColor ?? c.extendedPrimary100
        replyCountTextColor = s.replyCountTextColor ?? c.textSecondary
        replyCountTextStyle = s.replyCountTextStyle ?? theme.typography.bodyRegular
        threadSubscriptionTintColor = s.threadSubscriptionTintColor ?? c.iconTintPrimary
        threadSubscriptionSelectedTintColor = s.threadSubscriptionSelectedTintColor ?? c.iconTintHighlight
    }
}

/// The strip's measurements — v5's (`CometChatThreadedMessageHeader.swift`; threadheader/CometChatUI.md §1).
enum ThreadHeaderMetrics {
    /// The bubble section's top and bottom margin — v5's `p2` stack margin (`:14-19`).
    static let sectionVertical: CGFloat = 8
    /// The bar's vertical inset — `p1` (`:41-45`).
    static let barVertical: CGFloat = 4
    /// The bar's leading and trailing inset — `p5` (`:41-45`).
    static let barHorizontal: CGFloat = 20
    /// The bar's spacing — `p2` (`:38`).
    static let barSpacing: CGFloat = 8
    /// The bell's box — 24 × 24 (`:64-67`).
    static let bellSize: CGFloat = 24
    /// The bell glyph's point size — what v5's `.system` button draws an unconfigured symbol at.
    static let bellGlyph: CGFloat = 17
    /// The default height cap — v5's 250 (`:85`; batch plan §6.1 A12).
    static let maxHeight: CGFloat = 250
}
