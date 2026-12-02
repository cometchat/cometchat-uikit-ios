import Foundation

// The inline ``RichTextFormatter``s — Android's `BoldTextFormatter`, `ItalicTextFormatter`,
// `UnderlineTextFormatter`, `StrikethroughTextFormatter`, `InlineCodeTextFormatter`,
// `CodeBlockTextFormatter` and `LinkTextFormatter` (`chatuikit-core/…/core/formatter/`).
// Android repeats the same bounds and marker code in each; it is shared here through
// `RichTextFormatterSupport`, with the same results.

/// Bold, `**text**` — Android's `BoldTextFormatter`. Preview: `StyleSpan(BOLD)`.
public struct BoldTextFormatter: RichTextFormatter, Sendable {
    /// ``RichTextFormat/bold``.
    public let formatType: RichTextFormat = .bold
    /// The opening marker, `**`.
    public let markdownPrefix = "**"
    /// The closing marker, `**`.
    public let markdownSuffix = "**"

    /// Creates the formatter.
    public init() {}

    /// Wraps the selection in `**` on both sides; the selection stays on the wrapped text.
    public func applyFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.wrap(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// Removes the `**` immediately before and after the selection; the text is
    /// unchanged when they are not there.
    public func removeFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.unwrap(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// True if `**` sits immediately before and after the selection.
    public func isFormatApplied(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> Bool {
        RichTextFormatterSupport.isWrapped(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// The text with each `**…**` replaced by its content, marked ``RichTextPreviewSpan/bold``.
    public func getFormattedPreview(_ text: String) -> AttributedString {
        RichTextFormatterSupport.preview(text, Self.pattern, replacement: { $0.groups[1] }, span: { _ in .bold })
    }

    private static let pattern = KotlinRegex("\\*\\*(\(KotlinRegex.dot)+?)\\*\\*")
}

/// Italic, `_text_` — Android's `ItalicTextFormatter`. Preview: `StyleSpan(ITALIC)`.
public struct ItalicTextFormatter: RichTextFormatter, Sendable {
    /// ``RichTextFormat/italic``.
    public let formatType: RichTextFormat = .italic
    /// The opening marker, `_`.
    public let markdownPrefix = "_"
    /// The closing marker, `_`.
    public let markdownSuffix = "_"

    /// Creates the formatter.
    public init() {}

    /// Wraps the selection in `_` on both sides; the selection stays on the wrapped text.
    public func applyFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.wrap(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// Removes the `_` immediately before and after the selection; the text is
    /// unchanged when they are not there.
    public func removeFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.unwrap(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// True if `_` sits immediately before and after the selection.
    public func isFormatApplied(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> Bool {
        RichTextFormatterSupport.isWrapped(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// The text with each `_…_` replaced by its content, marked ``RichTextPreviewSpan/italic``.
    public func getFormattedPreview(_ text: String) -> AttributedString {
        RichTextFormatterSupport.preview(text, Self.pattern, replacement: { $0.groups[1] }, span: { _ in .italic })
    }

    // `_text_` but not `__text__`, on a word boundary and outside bare URLs (L306).
    private static let pattern = KotlinRegex.underscoreItalic
}

/// Underline, `<u>text</u>` — Android's `UnderlineTextFormatter`. Preview: `UnderlineSpan`.
public struct UnderlineTextFormatter: RichTextFormatter, Sendable {
    /// ``RichTextFormat/underline``.
    public let formatType: RichTextFormat = .underline
    /// The opening marker, `<u>`.
    public let markdownPrefix = "<u>"
    /// The closing marker, `</u>`.
    public let markdownSuffix = "</u>"

    /// Creates the formatter.
    public init() {}

    /// Wraps the selection in `<u>` and `</u>`; the selection stays on the wrapped text.
    public func applyFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.wrap(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// Removes the `<u>` and `</u>` immediately around the selection; the text is
    /// unchanged when they are not there.
    public func removeFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.unwrap(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// True if `<u>` sits immediately before the selection and `</u>` immediately
    /// after it.
    public func isFormatApplied(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> Bool {
        RichTextFormatterSupport.isWrapped(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// The text with each `<u>…</u>` replaced by its content, marked ``RichTextPreviewSpan/underline``.
    public func getFormattedPreview(_ text: String) -> AttributedString {
        RichTextFormatterSupport.preview(text, Self.pattern, replacement: { $0.groups[1] }, span: { _ in .underline })
    }

    private static let pattern = KotlinRegex("<u>(\(KotlinRegex.dot)+?)</u>")
}

/// Strikethrough, `~~text~~` — Android's `StrikethroughTextFormatter`. Preview:
/// `StrikethroughSpan`.
public struct StrikethroughTextFormatter: RichTextFormatter, Sendable {
    /// ``RichTextFormat/strikethrough``.
    public let formatType: RichTextFormat = .strikethrough
    /// The opening marker, `~~`.
    public let markdownPrefix = "~~"
    /// The closing marker, `~~`.
    public let markdownSuffix = "~~"

    /// Creates the formatter.
    public init() {}

    /// Wraps the selection in `~~` on both sides; the selection stays on the wrapped text.
    public func applyFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.wrap(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// Removes the `~~` immediately before and after the selection; the text is
    /// unchanged when they are not there.
    public func removeFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.unwrap(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// True if `~~` sits immediately before and after the selection.
    public func isFormatApplied(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> Bool {
        RichTextFormatterSupport.isWrapped(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// The text with each `~~…~~` replaced by its content, marked ``RichTextPreviewSpan/strikethrough``.
    public func getFormattedPreview(_ text: String) -> AttributedString {
        RichTextFormatterSupport.preview(text, Self.pattern, replacement: { $0.groups[1] }, span: { _ in .strikethrough })
    }

    private static let pattern = KotlinRegex("~~(\(KotlinRegex.dot)+?)~~")
}

/// Inline code, `` `text` `` — Android's `InlineCodeTextFormatter`. Preview: a background
/// colour and a monospace typeface.
public struct InlineCodeTextFormatter: RichTextFormatter, Sendable {
    /// ``RichTextFormat/inlineCode``.
    public let formatType: RichTextFormat = .inlineCode
    /// The opening marker, ```.
    public let markdownPrefix = "`"
    /// The closing marker, ```.
    public let markdownSuffix = "`"

    private let codeBackgroundColor: UInt32

    /// Creates the formatter.
    ///
    /// - Parameter codeBackgroundColor: ARGB; Android's default is `#E8E8E8`.
    public init(codeBackgroundColor: UInt32 = 0xFFE8_E8E8) {
        self.codeBackgroundColor = codeBackgroundColor
    }

    /// Wraps the selection in backticks; the selection stays on the wrapped text.
    public func applyFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.wrap(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// Removes the backticks immediately around the selection; the text is unchanged when
    /// they are not there.
    public func removeFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.unwrap(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// True if a backtick sits immediately before and after the selection.
    public func isFormatApplied(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> Bool {
        RichTextFormatterSupport.isWrapped(text, selectionStart, selectionEnd, prefix: markdownPrefix, suffix: markdownSuffix)
    }

    /// The text with each single-backtick span replaced by its content, marked
    /// ``RichTextPreviewSpan/code(backgroundColor:)`` with this formatter's colour.
    public func getFormattedPreview(_ text: String) -> AttributedString {
        let color = codeBackgroundColor
        return RichTextFormatterSupport.preview(text, Self.pattern, replacement: { $0.groups[1] },
                                                span: { _ in .code(backgroundColor: color) })
    }

    // `` `text` `` but not a ```` ``` ```` fence.
    private static let pattern = KotlinRegex("(?<!`)`([^`]+)`(?!`)")
}

/// Code block, a ```` ``` ```` fence on its own lines — Android's `CodeBlockTextFormatter`.
/// Preview: a background colour and a monospace typeface.
public struct CodeBlockTextFormatter: RichTextFormatter, Sendable {
    /// ``RichTextFormat/codeBlock``.
    public let formatType: RichTextFormat = .codeBlock
    /// The opening fence and its newline.
    public let markdownPrefix = "```\n"
    /// The newline and closing fence.
    public let markdownSuffix = "\n```"

    private let codeBackgroundColor: UInt32

    /// Creates the formatter.
    ///
    /// - Parameter codeBackgroundColor: ARGB; Android's default is `#E8E8E8`.
    public init(codeBackgroundColor: UInt32 = 0xFFE8_E8E8) {
        self.codeBackgroundColor = codeBackgroundColor
    }

    /// Wraps the selection in a fence, adding a newline before or after it when the
    /// selection does not already sit on its own lines.
    public func applyFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        let (start, end) = RichTextFormatterSupport.bounds(text, selectionStart, selectionEnd)
        let length = KotlinText.length(text)
        let selectedText = KotlinText.substring(text, start, end)
        // Ensure code block is on its own lines
        let prefix = start > 0 && KotlinText.char(text, start - 1) != 0x0A ? "\n" + markdownPrefix : markdownPrefix
        let suffix = end < length && KotlinText.char(text, end) != 0x0A ? markdownSuffix + "\n" : markdownSuffix
        let newText = KotlinText.replaceRange(text, start, end, prefix + selectedText + suffix)
        let prefixLength = KotlinText.length(prefix)
        return FormattedResult(text: newText, newSelectionStart: start + prefixLength,
                               newSelectionEnd: end + prefixLength)
    }

    /// Removes a fence found immediately before and after the selection, each with an
    /// optional newline.
    public func removeFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        let (start, end) = RichTextFormatterSupport.bounds(text, selectionStart, selectionEnd)

        // Look for prefix before selection, suffix after it
        let beforeText = KotlinText.substring(text, 0, start)
        let prefixMatch = Self.prefixAtEnd.find(beforeText)
        let afterText = KotlinText.substring(text, end)
        let suffixMatch = Self.suffixAtStart.find(afterText)

        if let prefixMatch, let suffixMatch {
            let prefixStart = prefixMatch.start
            let suffixEnd = end + suffixMatch.end
            let selectedContent = KotlinText.substring(text, start, end)
            let newText = KotlinText.replaceRange(text, prefixStart, suffixEnd, selectedContent)
            return FormattedResult(text: newText, newSelectionStart: prefixStart,
                                   newSelectionEnd: prefixStart + KotlinText.length(selectedContent))
        }

        // No formatting to remove
        return FormattedResult(text: text, newSelectionStart: start, newSelectionEnd: end)
    }

    /// True if a fence (with or without its newline) sits immediately before and after the
    /// selection.
    public func isFormatApplied(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> Bool {
        let (start, end) = RichTextFormatterSupport.bounds(text, selectionStart, selectionEnd)
        let beforeText = KotlinText.substring(text, 0, start)
        let hasPrefix = KotlinText.endsWith(beforeText, "```\n") || KotlinText.endsWith(beforeText, "```")
        let afterText = KotlinText.substring(text, end)
        let hasSuffix = KotlinText.startsWith(afterText, "\n```") || KotlinText.startsWith(afterText, "```")
        return hasPrefix && hasSuffix
    }

    /// The text with each fenced block replaced by its content, marked
    /// ``RichTextPreviewSpan/code(backgroundColor:)`` with this formatter's colour.
    public func getFormattedPreview(_ text: String) -> AttributedString {
        let color = codeBackgroundColor
        return RichTextFormatterSupport.preview(text, Self.pattern, replacement: { $0.groups[1] },
                                                span: { _ in .code(backgroundColor: color) })
    }

    // ICU's `$` without multi-line mode matches as Java's: at the end, or before a final
    // line terminator.
    private static let prefixAtEnd = KotlinRegex("```\\n?$")
    private static let suffixAtStart = KotlinRegex("^\\n?```")
    private static let pattern = KotlinRegex("```\\n?([\\s\\S]*?)\\n?```")
}

/// Link, `[text](url)` — Android's `LinkTextFormatter`. Preview: `URLSpan(url)`.
public struct LinkTextFormatter: RichTextFormatter, Sendable {
    /// ``RichTextFormat/link``.
    public let formatType: RichTextFormat = .link
    /// The opening marker, `[`.
    public let markdownPrefix = "["
    /// The closing marker for an empty URL, `]()`.
    public let markdownSuffix = "]()"

    /// Creates the formatter.
    public init() {}

    /// Wraps the selection as `[text]()` and puts the caret between the parentheses.
    public func applyFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        let (start, end) = RichTextFormatterSupport.bounds(text, selectionStart, selectionEnd)
        let selectedText = KotlinText.substring(text, start, end)
        let newText = KotlinText.replaceRange(text, start, end, "[\(selectedText)]()")
        // Position cursor inside the URL parentheses, after "]("
        let urlPosition = start + KotlinText.length(selectedText) + 3
        return FormattedResult(text: newText, newSelectionStart: urlPosition, newSelectionEnd: urlPosition)
    }

    /// Wraps the selection as `[text](url)` and selects the whole link.
    public func applyFormatWithUrl(_ text: String, _ selectionStart: Int, _ selectionEnd: Int,
                                   _ url: String) -> FormattedResult {
        let (start, end) = RichTextFormatterSupport.bounds(text, selectionStart, selectionEnd)
        let selectedText = KotlinText.substring(text, start, end)
        let formattedText = "[\(selectedText)](\(url))"
        let newText = KotlinText.replaceRange(text, start, end, formattedText)
        return FormattedResult(text: newText, newSelectionStart: start,
                               newSelectionEnd: start + KotlinText.length(formattedText))
    }

    /// Replaces the first link containing the selection with its text.
    public func removeFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        let (start, end) = RichTextFormatterSupport.bounds(text, selectionStart, selectionEnd)
        for match in Self.pattern.findAll(text) where start >= match.start && end <= match.end {
            let linkText = match.groups[1]
            let newText = KotlinText.replaceRange(text, match.start, match.end, linkText)
            return FormattedResult(text: newText, newSelectionStart: match.start,
                                   newSelectionEnd: match.start + KotlinText.length(linkText))
        }
        // No formatting to remove
        return FormattedResult(text: text, newSelectionStart: start, newSelectionEnd: end)
    }

    /// True if the selection lies within a `[text](url)` link.
    public func isFormatApplied(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> Bool {
        let (start, end) = RichTextFormatterSupport.bounds(text, selectionStart, selectionEnd)
        return Self.pattern.findAll(text).contains { start >= $0.start && end <= $0.end }
    }

    /// The text with each `[text](url)` replaced by its text, marked
    /// ``RichTextPreviewSpan/link(url:)``.
    public func getFormattedPreview(_ text: String) -> AttributedString {
        RichTextFormatterSupport.preview(text, Self.pattern, replacement: { $0.groups[1] },
                                         span: { .link(url: $0.groups[2]) })
    }

    /// The URL of the link at `position` (inclusive of its end), or `nil`.
    public func extractUrl(_ text: String, _ position: Int) -> String? {
        Self.pattern.findAll(text).first { position >= $0.start && position <= $0.end }?.groups[2]
    }

    /// The text of the link at `position` (inclusive of its end), or `nil`.
    public func extractLinkText(_ text: String, _ position: Int) -> String? {
        Self.pattern.findAll(text).first { position >= $0.start && position <= $0.end }?.groups[1]
    }

    private static let pattern = RichTextSpanManager.linkRegex
}
