import SwiftUI
import CometChatCore

// The text bubble's content style (bubbles.md §4.1, B4): sparse, every property Optional,
// nested on `MessageBubbleStyle` so the list's incoming and outgoing styles each carry one —
// Compose's `CometChatMessageBubbleStyle.textBubbleStyle` (`CometChatMessageBubbleStyle.kt:100`).
// Unset values come from the bubble's resolved container style and v5's defaults at render.

public struct TextBubbleStyle: Equatable, Sendable {
    /// The message text. Default: the bubble's `textColor` (v5 `neutral900` incoming, `white`
    /// outgoing — `TextBubbleStyle.swift:51-56`).
    public var textColor: Color?
    /// The message text's font. Default: the bubble's `textFont` (v5 Body regular).
    public var textFont: Font?
    /// Markdown links. Default v5's highlight: `info` incoming, `white` outgoing
    /// (`TextBubbleStyle.swift:51-56`).
    public var linkColor: Color?
    /// Mentions of someone else; its 20 % tint is the run's background. Default v5's bubble
    /// mention style: `primary` incoming, `white` outgoing (`CometChatMentionsFormatter.swift:50-70`).
    /// A mention of the logged-in user, and mention-all, stay `warning`.
    public var mentionColor: Color?
    /// Code blocks and inline code. Default v5's: `neutral200` on the incoming palette, white
    /// 10 % on the outgoing (`MessagesDataSource.swift:1097-1107`).
    public var codeBackground: Color?
    /// Code-block text, and inline code. Default: the text colour for a block; for inline
    /// code v5's accent — `extendedPrimary700` incoming, `white` outgoing — until the text
    /// colour is customised, then the text colour (`MessagesDataSource.swift:1121-1126`).
    public var codeTextColor: Color?
    /// A block quote's bar. Default v5's: `primary` on the incoming palette, `white` on the
    /// outgoing (`CometChatTextBubble.swift:438-455`).
    public var quoteBarColor: Color?

    // The two link-preview fields are declared by Compose and never read there
    // (`style/CometChatTextBubbleStyle.kt:80-81`), so inert here too — API parity, pinned by a
    // test that they change no pixel (android-bugs.md L23; bubbles.md B4). The Kotlin toolkit
    // reads them; UIKit applies them. `separatorColor`, which Compose never reads either (`:71`),
    // draws the translation's separator here, as UIKit does (ENG-57995).
    /// The 1 pt line between a translated message's text and its translation. Default
    /// `neutral400` incoming (v5's), white 20 % outgoing (UIKit's, `MessageListStyle.swift:375`).
    public var separatorColor: Color?
    /// Inert on the SwiftUI side (L23).
    public var linkPreviewStrokeColor: Color?
    /// Inert on the SwiftUI side (L23).
    public var linkPreviewStrokeWidth: CGFloat?

    public init(textColor: Color? = nil, textFont: Font? = nil, linkColor: Color? = nil,
                mentionColor: Color? = nil, codeBackground: Color? = nil, codeTextColor: Color? = nil,
                quoteBarColor: Color? = nil, separatorColor: Color? = nil,
                linkPreviewStrokeColor: Color? = nil, linkPreviewStrokeWidth: CGFloat? = nil) {
        self.textColor = textColor; self.textFont = textFont; self.linkColor = linkColor
        self.mentionColor = mentionColor; self.codeBackground = codeBackground
        self.codeTextColor = codeTextColor; self.quoteBarColor = quoteBarColor
        self.separatorColor = separatorColor; self.linkPreviewStrokeColor = linkPreviewStrokeColor
        self.linkPreviewStrokeWidth = linkPreviewStrokeWidth
    }

    /// `self`'s values over `base`'s, field by field.
    public func merged(over base: TextBubbleStyle?) -> TextBubbleStyle {
        guard let base else { return self }
        return TextBubbleStyle(
            textColor: textColor ?? base.textColor, textFont: textFont ?? base.textFont,
            linkColor: linkColor ?? base.linkColor, mentionColor: mentionColor ?? base.mentionColor,
            codeBackground: codeBackground ?? base.codeBackground,
            codeTextColor: codeTextColor ?? base.codeTextColor,
            quoteBarColor: quoteBarColor ?? base.quoteBarColor,
            separatorColor: separatorColor ?? base.separatorColor,
            linkPreviewStrokeColor: linkPreviewStrokeColor ?? base.linkPreviewStrokeColor,
            linkPreviewStrokeWidth: linkPreviewStrokeWidth ?? base.linkPreviewStrokeWidth)
    }
}

/// The text bubble's style with every drawn value decided.
struct ResolvedTextBubbleStyle {
    let textColor: Color
    let textFont: Font
    let linkColor: Color
    let codeBackground: Color
    let codeTextColor: Color
    let inlineCodeTextColor: Color
    let codeFont: Font
    let languageFont: Font
    let languageColor: Color
    let quoteBarColor: Color
    let quoteBackground: Color
    /// Whether code, quotes and inline code take the outgoing (light-on-dark) palette.
    let usesOutgoingPalette: Bool
    private let alignment: MessageAlignment
    private let mentionColor: Color?
    private let selfMentionColor: Color

    init(_ s: TextBubbleStyle, alignment: MessageAlignment, bubble: ResolvedMessageBubbleStyle?,
         theme: CometChatTheme, colorScheme: ColorScheme, dynamicTypeSize: DynamicTypeSize) {
        let c = theme.colors(for: colorScheme)
        let isDark = colorScheme == .dark
        func constant(_ k: CometChatPalette.Constant) -> Color {
            CometChatColorScheme.color(CometChatPalette.color(k, isDark ? .dark : .light))
        }
        self.alignment = alignment
        textColor = s.textColor ?? bubble?.textColor ?? (alignment == .outgoing ? c.white : c.neutral900)
        textFont = s.textFont ?? bubble?.textFont ?? theme.typography.bodyRegular
        // Compose picks the code / quote palette from the resolved text colour as well as the
        // side, so an outgoing style drawn on the leading side still reads
        // (`CometChatTextBubble.kt:211-217`, `isLight` `:947-948`).
        usesOutgoingPalette = alignment == .outgoing
            || Self.isLight(textColor, colorScheme: colorScheme)
        linkColor = s.linkColor ?? (alignment == .outgoing ? c.white : c.info)
        mentionColor = s.mentionColor
        selfMentionColor = c.warning
        codeBackground = s.codeBackground
            ?? (usesOutgoingPalette ? constant(.bubbleOutgoingCodeBackground) : c.neutral200)
        codeTextColor = s.codeTextColor ?? textColor
        inlineCodeTextColor = s.codeTextColor
            ?? (s.textColor != nil ? textColor : (usesOutgoingPalette ? c.white : c.extendedPrimary700))
        quoteBarColor = s.quoteBarColor ?? (usesOutgoingPalette ? c.white : c.primary)
        // v5's incoming quote box is `UIColor.white` — the `white` token (`CometChatTextBubble.swift:451-454`).
        quoteBackground = usesOutgoingPalette ? constant(.bubbleOutgoingQuoteBackground) : c.white
        languageColor = constant(usesOutgoingPalette ? .bubbleCodeLanguageOutgoing : .bubbleCodeLanguageIncoming)
        // v5: monospaced, one point below the body (14 − 1), scaled on the body curve
        // (`CometChatTextBubble.swift:668`); Android's language label is 11 (`.kt:836-839`).
        codeFont = Self.monospaced(13, dynamicTypeSize)
        languageFont = Self.monospaced(11, dynamicTypeSize)
    }

    /// A mention run's text and background: the formatter's slot decides which style — the
    /// crossed Android names (`MentionStyleSlot`) — and v5's bubble mention styles fill it:
    /// someone else in `primary` (incoming) or `white` (outgoing), the logged-in user and
    /// mention-all in `warning`, each over its colour at 20 % (`CometChatMentionsFormatter.swift:50-70`).
    func mention(_ slot: MentionStyleSlot?, isSelf: Bool, theme: CometChatTheme,
                 colorScheme: ColorScheme) -> (text: Color, background: Color) {
        let c = theme.colors(for: colorScheme)
        let text: Color
        switch slot {
        case .outgoingBubbleSelfTag?, .incomingBubbleSelfTag?:
            text = selfMentionColor
        case .outgoingBubbleTag?:
            text = mentionColor ?? c.primary
        case .incomingBubbleTag?:
            text = mentionColor ?? c.white
        default:
            text = isSelf ? selfMentionColor : (mentionColor ?? (alignment == .outgoing ? c.white : c.primary))
        }
        return (text, text.opacity(0.2))
    }

    /// Compose's `Color.isLight()`: not transparent, relative luminance above 0.5.
    static func isLight(_ color: Color, colorScheme: ColorScheme) -> Bool {
        let trait = UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(color).resolvedColor(with: trait).getRed(&r, green: &g, blue: &b, alpha: &a) else { return false }
        func linear(_ v: CGFloat) -> CGFloat { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return a > 0 && 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b) > 0.5
    }

    /// The monospaced system font at `size`, scaled as the type scale is — `UIFontMetrics.default`,
    /// uncapped (appearance spec §2).
    static func monospaced(_ size: CGFloat, _ dynamicTypeSize: DynamicTypeSize) -> Font {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        return Font(UIFontMetrics.default.scaledFont(for: .monospacedSystemFont(ofSize: size, weight: .regular),
                                                     compatibleWith: traits))
    }
}
