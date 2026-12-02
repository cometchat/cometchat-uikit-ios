import Foundation

/// Which rich-text formats the composer offers — Android's `RichTextConfiguration`
/// (`chatuikit-core/…/core/formatter/RichTextConfiguration.kt`). Everything is off by
/// default, as on Android.
public struct RichTextConfiguration: Hashable, Sendable {
    /// Bold, `**text**`.
    public var enableBold: Bool
    /// Italic, `_text_`.
    public var enableItalic: Bool
    /// Underline, `<u>text</u>`.
    public var enableUnderline: Bool
    /// Strikethrough, `~~text~~`.
    public var enableStrikethrough: Bool
    /// Inline code, `` `text` ``.
    public var enableInlineCode: Bool
    /// Code block, a fenced block.
    public var enableCodeBlock: Bool
    /// Link, `[text](url)`.
    public var enableLink: Bool
    /// Bullet list, `- item`.
    public var enableBulletList: Bool
    /// Ordered list, `1. item`.
    public var enableOrderedList: Bool
    /// Blockquote, `> text`.
    public var enableBlockquote: Bool

    /// Creates a configuration; every format defaults to off.
    public init(enableBold: Bool = false,
                enableItalic: Bool = false,
                enableUnderline: Bool = false,
                enableStrikethrough: Bool = false,
                enableInlineCode: Bool = false,
                enableCodeBlock: Bool = false,
                enableLink: Bool = false,
                enableBulletList: Bool = false,
                enableOrderedList: Bool = false,
                enableBlockquote: Bool = false) {
        self.enableBold = enableBold
        self.enableItalic = enableItalic
        self.enableUnderline = enableUnderline
        self.enableStrikethrough = enableStrikethrough
        self.enableInlineCode = enableInlineCode
        self.enableCodeBlock = enableCodeBlock
        self.enableLink = enableLink
        self.enableBulletList = enableBulletList
        self.enableOrderedList = enableOrderedList
        self.enableBlockquote = enableBlockquote
    }

    /// True if any format is enabled.
    public func hasAnyEnabled() -> Bool {
        enableBold || enableItalic || enableUnderline || enableStrikethrough ||
            enableInlineCode || enableCodeBlock || enableLink ||
            enableBulletList || enableOrderedList || enableBlockquote
    }

    /// The enabled formats, in Android's order.
    public func getEnabledFormats() -> [RichTextFormat] {
        var result: [RichTextFormat] = []
        if enableBold { result.append(.bold) }
        if enableItalic { result.append(.italic) }
        if enableUnderline { result.append(.underline) }
        if enableStrikethrough { result.append(.strikethrough) }
        if enableInlineCode { result.append(.inlineCode) }
        if enableCodeBlock { result.append(.codeBlock) }
        if enableLink { result.append(.link) }
        if enableBulletList { result.append(.bulletList) }
        if enableOrderedList { result.append(.orderedList) }
        if enableBlockquote { result.append(.blockquote) }
        return result
    }

    /// Every format enabled.
    public static func allEnabled() -> RichTextConfiguration {
        RichTextConfiguration(enableBold: true, enableItalic: true, enableUnderline: true,
                              enableStrikethrough: true, enableInlineCode: true, enableCodeBlock: true,
                              enableLink: true, enableBulletList: true, enableOrderedList: true,
                              enableBlockquote: true)
    }

    /// Bold, italic, underline and strikethrough.
    public static func basicFormatting() -> RichTextConfiguration {
        RichTextConfiguration(enableBold: true, enableItalic: true, enableUnderline: true,
                              enableStrikethrough: true)
    }

    /// Inline code and code block.
    public static func codeFormatting() -> RichTextConfiguration {
        RichTextConfiguration(enableInlineCode: true, enableCodeBlock: true)
    }

    /// Bullet and ordered lists.
    public static func listFormatting() -> RichTextConfiguration {
        RichTextConfiguration(enableBulletList: true, enableOrderedList: true)
    }
}
