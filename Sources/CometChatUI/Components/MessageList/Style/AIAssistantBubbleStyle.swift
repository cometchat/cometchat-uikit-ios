import SwiftUI
import CometChatCore

// The AI assistant bubble's style (bubbles.md §4.15, B4): sparse, every property Optional — Compose's
// twelve `CometChatAIAssistantBubbleStyle` fields (`aiassistantbubble/CometChatAIAssistantBubbleStyle.kt:37-50`),
// named as this Kit names them (`strokeWidth` / `strokeColor` → `borderWidth` / `borderColor`,
// `TextStyle` → `Font`). Unset values take v5's look at render.
//
// **A list never reaches it** (android-bugs.md L13). `MessageBubbleStyle.aiAssistantBubbleStyle`
// exists, as on Compose's `CometChatMessageBubbleStyle` (`:97`), and is dropped before render — Compose's
// renderer builds a local `BubbleStyles` without it (`CometChatMessageBubble.kt:721-738`) and falls
// back to `incoming()` (`InternalContentRenderer.kt:1603`). Only a bubble drawn directly —
// `CometChatAIAssistantBubble(message:style:)`, as Compose's composable takes `style` — reads one.

public struct AIAssistantBubbleStyle: Equatable, Sendable {
    /// The bubble's own fill, inside the row's container. Default clear: Compose's `incoming()`
    /// leaves the colour to the container (`:121-123`), and v5 never applies its style's
    /// `backgroundColor01` (`CometChatAIAssistantBubble.swift:49-53` sets text only).
    public var backgroundColor: Color?
    /// The reply's text. Default v5's `textPrimary` (`CometChatAIAssistantBubbleStyle.swift:37`).
    public var textColor: Color?
    /// The reply's font. Default v5's Body regular (`:36`).
    public var textFont: Font?
    /// The bubble's own corner. Default 0 — Compose's (`:126`); v5 rounds nothing here.
    public var cornerRadius: CGFloat?
    /// The bubble's own border. Default 0 wide — v5's (`:40`).
    public var borderWidth: CGFloat?
    /// The border's colour. Default v5's `neutral200` (`:39`).
    public var borderColor: Color?
    /// The thinking label. Default v5's `textTertiary` (`CometChatStreamBubble.swift:528`).
    public var shimmerTextColor: Color?
    /// The thinking label's font. Default v5's Heading4 regular (`:527`).
    public var shimmerTextFont: Font?
    /// The interrupted stream's error box. Default v5's `errorColor100` (`:104`), the
    /// `moderationBackground` constant.
    public var errorBackgroundColor: Color?
    /// The error text. Default v5's `errorColor` (`:111`).
    public var errorTextColor: Color?
    /// The error text's font. Default v5's Caption1 regular (`:112`).
    public var errorTextFont: Font?
    /// The error glyph — Compose's 16 dp alert circle (`CometChatAIAssistantBubble.kt:483-488`); v5
    /// draws none. Default `error`, Compose's.
    public var errorIconTint: Color?

    public init(backgroundColor: Color? = nil, textColor: Color? = nil, textFont: Font? = nil,
                cornerRadius: CGFloat? = nil, borderWidth: CGFloat? = nil, borderColor: Color? = nil,
                shimmerTextColor: Color? = nil, shimmerTextFont: Font? = nil,
                errorBackgroundColor: Color? = nil, errorTextColor: Color? = nil, errorTextFont: Font? = nil,
                errorIconTint: Color? = nil) {
        self.backgroundColor = backgroundColor; self.textColor = textColor; self.textFont = textFont
        self.cornerRadius = cornerRadius; self.borderWidth = borderWidth; self.borderColor = borderColor
        self.shimmerTextColor = shimmerTextColor; self.shimmerTextFont = shimmerTextFont
        self.errorBackgroundColor = errorBackgroundColor; self.errorTextColor = errorTextColor
        self.errorTextFont = errorTextFont; self.errorIconTint = errorIconTint
    }
}

/// The AI bubble's style with every drawn value decided.
struct ResolvedAIAssistantBubbleStyle {
    let backgroundColor: Color
    let textColor: Color
    let textFont: Font
    let cornerRadius: CGFloat
    let borderWidth: CGFloat
    let borderColor: Color
    let shimmerTextColor: Color
    let shimmerTextFont: Font
    let errorBackgroundColor: Color
    let errorTextColor: Color
    let errorTextFont: Font
    let errorIconTint: Color
    /// The markdown's style: the text bubble's, over this bubble's text colour and font, with v5's
    /// AI link colour — `primary` (`MarkdownParserBubble.swift:21-24`).
    let markdown: ResolvedTextBubbleStyle

    init(_ s: AIAssistantBubbleStyle?, theme: CometChatTheme, colorScheme: ColorScheme,
         dynamicTypeSize: DynamicTypeSize) {
        let s = s ?? AIAssistantBubbleStyle()
        let c = theme.colors(for: colorScheme), t = theme.typography
        backgroundColor = s.backgroundColor ?? .clear
        textColor = s.textColor ?? c.textPrimary
        textFont = s.textFont ?? t.bodyRegular
        cornerRadius = s.cornerRadius ?? 0
        borderWidth = s.borderWidth ?? 0
        borderColor = s.borderColor ?? c.neutral200
        shimmerTextColor = s.shimmerTextColor ?? c.textTertiary
        shimmerTextFont = s.shimmerTextFont ?? t.heading4Regular
        errorBackgroundColor = s.errorBackgroundColor ?? CometChatColorScheme.color(
            CometChatPalette.color(.moderationBackground, colorScheme == .dark ? .dark : .light))
        errorTextColor = s.errorTextColor ?? c.error
        errorTextFont = s.errorTextFont ?? t.caption1Regular
        errorIconTint = s.errorIconTint ?? c.error
        // Always the incoming palette: Compose draws every reply with `incoming()` (L13).
        markdown = ResolvedTextBubbleStyle(TextBubbleStyle(textColor: textColor, textFont: textFont, linkColor: c.primary),
                                           alignment: .incoming, bubble: nil, theme: theme,
                                           colorScheme: colorScheme, dynamicTypeSize: dynamicTypeSize)
    }
}
