import Foundation

// The line ``RichTextFormatter``s — Android's `BulletListTextFormatter`,
// `OrderedListTextFormatter` and `BlockquoteTextFormatter`
// (`chatuikit-core/…/core/formatter/`). Each prefixes the selected lines (`- `, `N. `,
// `> `); the prefix is the format.

/// Bullet list, `- item` — Android's `BulletListTextFormatter`. Preview: `BulletSpan`.
public struct BulletListTextFormatter: RichTextFormatter, Sendable {
    /// ``RichTextFormat/bulletList``.
    public let formatType: RichTextFormat = .bulletList
    /// The line prefix, `- `.
    public let markdownPrefix = "- "
    /// Empty: a line format has no closing marker.
    public let markdownSuffix = ""

    private let bulletGapWidth: Int
    private let bulletColor: UInt32?

    /// Creates the formatter.
    ///
    /// - Parameters:
    ///   - bulletGapWidth: Android's default is 16.
    ///   - bulletColor: ARGB; `nil` uses the text colour, as on Android.
    public init(bulletGapWidth: Int = 16, bulletColor: UInt32? = nil) {
        self.bulletGapWidth = bulletGapWidth
        self.bulletColor = bulletColor
    }

    /// Prefixes each non-blank line not already a bullet; with a caret, inserts `- `.
    public func applyFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.prefixLines(text, selectionStart, selectionEnd, prefix: markdownPrefix) { lines in
            lines.map { line in
                !KotlinText.isBlank(line) && !KotlinText.startsWith(KotlinText.trimStart(line), "- ")
                    ? markdownPrefix + line : line
            }
        }
    }

    /// Removes the first `- ` from each line whose trimmed text starts with it.
    public func removeFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.unprefixLines(text, selectionStart, selectionEnd) { lines in
            lines.map { line in
                KotlinText.startsWith(KotlinText.trimStart(line), "- ")
                    ? KotlinText.replaceFirst(line, "- ", "") : line
            }
        }
    }

    /// True when every line of the selection is blank or a bullet; false for a caret.
    public func isFormatApplied(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> Bool {
        RichTextFormatterSupport.allLines(text, selectionStart, selectionEnd) { line in
            KotlinText.isBlank(line) || KotlinText.startsWith(KotlinText.trimStart(line), "- ")
        }
    }

    /// The text with each `- item` line replaced by its item, marked
    /// ``RichTextPreviewSpan/bullet(gapWidth:color:)``.
    public func getFormattedPreview(_ text: String) -> AttributedString {
        let span = RichTextPreviewSpan.bullet(gapWidth: bulletGapWidth, color: bulletColor)
        return RichTextFormatterSupport.preview(text, Self.pattern, replacement: { $0.groups[1] }, span: { _ in span })
    }

    /// Inserts `\n- ` at `cursorPosition`, caret after it.
    public func addNewBulletItem(_ text: String, _ cursorPosition: Int) -> FormattedResult {
        let newText = KotlinText.insert(text, cursorPosition, "\n" + markdownPrefix)
        let caret = cursorPosition + 1 + KotlinText.length(markdownPrefix)
        return FormattedResult(text: newText, newSelectionStart: caret, newSelectionEnd: caret)
    }

    private static let pattern = KotlinRegex("(?m)^- (\(KotlinRegex.dot)+)$")
}

/// Ordered list, `1. item` — Android's `OrderedListTextFormatter`. Preview:
/// `LeadingMarginSpan.Standard`.
public struct OrderedListTextFormatter: RichTextFormatter, Sendable {
    /// ``RichTextFormat/orderedList``.
    public let formatType: RichTextFormat = .orderedList
    /// The prefix inserted at a caret, `1. `.
    public let markdownPrefix = "1. "
    /// Empty: a line format has no closing marker.
    public let markdownSuffix = ""

    private let leadingMargin: Int

    /// Creates the formatter.
    ///
    /// - Parameter leadingMargin: Android's default is 32.
    public init(leadingMargin: Int = 32) {
        self.leadingMargin = leadingMargin
    }

    /// Numbers the selected lines from 1: non-blank lines are prefixed, numbered lines
    /// renumbered; with a caret, inserts `1. `.
    public func applyFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.prefixLines(text, selectionStart, selectionEnd, prefix: markdownPrefix) { lines in
            var lineNumber: Int32 = 1
            return lines.map { line in
                if !KotlinText.isBlank(line) && !Self.isNumberedLine(line) {
                    let formatted = "\(lineNumber). \(line)"
                    lineNumber &+= 1
                    return formatted
                } else if Self.isNumberedLine(line) {
                    // Re-number existing numbered lines
                    let content = Self.numberPrefix.replaceAll(line, with: "")
                    let formatted = "\(lineNumber). \(content)"
                    lineNumber &+= 1
                    return formatted
                } else {
                    return line
                }
            }
        }
    }

    /// Removes the number prefix from each numbered line.
    public func removeFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.unprefixLines(text, selectionStart, selectionEnd) { lines in
            lines.map { Self.isNumberedLine($0) ? Self.numberPrefix.replaceAll($0, with: "") : $0 }
        }
    }

    /// True when every line of the selection is blank or numbered; false for a caret.
    public func isFormatApplied(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> Bool {
        RichTextFormatterSupport.allLines(text, selectionStart, selectionEnd) { line in
            KotlinText.isBlank(line) || Self.isNumberedLine(line)
        }
    }

    /// The text with each `N. item` line kept as `N. item`, marked
    /// ``RichTextPreviewSpan/leadingMargin(_:)``.
    public func getFormattedPreview(_ text: String) -> AttributedString {
        let span = RichTextPreviewSpan.leadingMargin(leadingMargin)
        return RichTextFormatterSupport.preview(text, Self.pattern,
                                                replacement: { "\($0.groups[1]). \($0.groups[2])" },
                                                span: { _ in span })
    }

    /// Inserts a line numbered one past the current line's number (1 if it has none) at
    /// `cursorPosition`, caret after it.
    public func addNewNumberedItem(_ text: String, _ cursorPosition: Int) -> FormattedResult {
        let beforeCursor = KotlinText.substring(text, 0, cursorPosition)
        let lastLineStart = KotlinText.lastIndexOf(beforeCursor, "\n") + 1
        let currentLine = KotlinText.substring(beforeCursor, lastLineStart)
        let nextNumber: Int32
        if Self.isNumberedLine(currentLine) {
            let match = Self.leadingNumber.find(KotlinText.trimStart(currentLine))
            nextNumber = (match.flatMap { KotlinText.toIntOrNull($0.groups[1]) } ?? 0) &+ 1
        } else {
            nextNumber = 1
        }
        let insertion = "\n\(nextNumber). "
        let newText = KotlinText.insert(text, cursorPosition, insertion)
        let caret = cursorPosition + KotlinText.length(insertion)
        return FormattedResult(text: newText, newSelectionStart: caret, newSelectionEnd: caret)
    }

    /// A line whose trimmed text is `N.` then whitespace.
    private static func isNumberedLine(_ line: String) -> Bool {
        numberedLine.matches(KotlinText.trimStart(line))
    }

    private static let numberedLine = KotlinRegex("^[0-9]+\\.\(KotlinRegex.space)\(KotlinRegex.dot)*")
    private static let numberPrefix = KotlinRegex("^[0-9]+\\.\(KotlinRegex.space)*")
    private static let leadingNumber = KotlinRegex("^([0-9]+)\\.")
    private static let pattern = KotlinRegex("(?m)^([0-9]+)\\.\(KotlinRegex.space)(\(KotlinRegex.dot)+)$")
}

/// Blockquote, `> text` — Android's `BlockquoteTextFormatter`. Preview: `QuoteSpan`.
public struct BlockquoteTextFormatter: RichTextFormatter, Sendable {
    /// ``RichTextFormat/blockquote``.
    public let formatType: RichTextFormat = .blockquote
    /// The line prefix, `> `.
    public let markdownPrefix = "> "
    /// Empty: a line format has no closing marker.
    public let markdownSuffix = ""

    private let quoteColor: UInt32
    // Declared and never read on Android either: the preview is `QuoteSpan(quoteColor)`.
    private let quoteStripeWidth: Int
    private let quoteGapWidth: Int

    /// Creates the formatter.
    ///
    /// - Parameters:
    ///   - quoteColor: ARGB; Android's default is `#CCCCCC`.
    ///   - quoteStripeWidth: Android's default is 4; unused, as on Android.
    ///   - quoteGapWidth: Android's default is 16; unused, as on Android.
    public init(quoteColor: UInt32 = 0xFFCC_CCCC,
                quoteStripeWidth: Int = 4, quoteGapWidth: Int = 16) {
        self.quoteColor = quoteColor
        self.quoteStripeWidth = quoteStripeWidth
        self.quoteGapWidth = quoteGapWidth
    }

    /// Prefixes each non-blank line not already quoted; with a caret, inserts `> `.
    public func applyFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.prefixLines(text, selectionStart, selectionEnd, prefix: markdownPrefix) { lines in
            lines.map { line in
                !KotlinText.isBlank(line) && !KotlinText.startsWith(KotlinText.trimStart(line), "> ")
                    ? markdownPrefix + line : line
            }
        }
    }

    /// Removes the first `> ` from each line whose trimmed text starts with it.
    public func removeFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult {
        RichTextFormatterSupport.unprefixLines(text, selectionStart, selectionEnd) { lines in
            lines.map { line in
                KotlinText.startsWith(KotlinText.trimStart(line), "> ")
                    ? KotlinText.replaceFirst(line, "> ", "") : line
            }
        }
    }

    /// True when every line of the selection is blank or quoted; false for a caret.
    public func isFormatApplied(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> Bool {
        RichTextFormatterSupport.allLines(text, selectionStart, selectionEnd) { line in
            KotlinText.isBlank(line) || KotlinText.startsWith(KotlinText.trimStart(line), "> ")
        }
    }

    /// The text with each `> text` line replaced by its text, marked
    /// ``RichTextPreviewSpan/quote(color:)``.
    public func getFormattedPreview(_ text: String) -> AttributedString {
        let span = RichTextPreviewSpan.quote(color: quoteColor)
        return RichTextFormatterSupport.preview(text, Self.pattern, replacement: { $0.groups[1] }, span: { _ in span })
    }

    /// Inserts `\n> ` at `cursorPosition`, caret after it.
    public func addNewQuoteLine(_ text: String, _ cursorPosition: Int) -> FormattedResult {
        let newText = KotlinText.insert(text, cursorPosition, "\n" + markdownPrefix)
        let caret = cursorPosition + 1 + KotlinText.length(markdownPrefix)
        return FormattedResult(text: newText, newSelectionStart: caret, newSelectionEnd: caret)
    }

    private static let pattern = KotlinRegex("(?m)^> (\(KotlinRegex.dot)+)$")
}
