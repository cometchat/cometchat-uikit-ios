import Foundation

/// Coordinates the ``RichTextFormatter``s a ``RichTextConfiguration`` enables — Android's
/// `RichTextFormatterManager` (`chatuikit-core/…/core/formatter/RichTextFormatterManager.kt`).
///
/// Public on Android and called by neither Android toolkit; ported for parity.
public final class RichTextFormatterManager {

    private let configuration: RichTextConfiguration
    /// Android's `LinkedHashMap`, in its insertion order.
    private var formatters: [(RichTextFormat, any RichTextFormatter)] = []

    /// Creates the manager with a formatter for each format `configuration` enables.
    public init(configuration: RichTextConfiguration) {
        self.configuration = configuration
        initializeFormatters()
    }

    private func initializeFormatters() {
        if configuration.enableBold { formatters.append((.bold, BoldTextFormatter())) }
        if configuration.enableItalic { formatters.append((.italic, ItalicTextFormatter())) }
        if configuration.enableUnderline { formatters.append((.underline, UnderlineTextFormatter())) }
        if configuration.enableStrikethrough { formatters.append((.strikethrough, StrikethroughTextFormatter())) }
        if configuration.enableInlineCode { formatters.append((.inlineCode, InlineCodeTextFormatter())) }
        if configuration.enableCodeBlock { formatters.append((.codeBlock, CodeBlockTextFormatter())) }
        if configuration.enableLink { formatters.append((.link, LinkTextFormatter())) }
        if configuration.enableBulletList { formatters.append((.bulletList, BulletListTextFormatter())) }
        if configuration.enableOrderedList { formatters.append((.orderedList, OrderedListTextFormatter())) }
        if configuration.enableBlockquote { formatters.append((.blockquote, BlockquoteTextFormatter())) }
    }

    /// The enabled formats.
    public func getEnabledFormats() -> [RichTextFormat] {
        formatters.map(\.0)
    }

    /// True if `format` is enabled.
    public func isFormatEnabled(_ format: RichTextFormat) -> Bool {
        getFormatter(format) != nil
    }

    /// Applies `format`, or `nil` when it is not enabled.
    public func applyFormat(_ format: RichTextFormat, _ text: String,
                            _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult? {
        getFormatter(format)?.applyFormat(text, selectionStart, selectionEnd)
    }

    /// Removes `format`, or `nil` when it is not enabled.
    public func removeFormat(_ format: RichTextFormat, _ text: String,
                             _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult? {
        getFormatter(format)?.removeFormat(text, selectionStart, selectionEnd)
    }

    /// Removes `format` if it surrounds the selection, else applies it; `nil` when it is not
    /// enabled.
    public func toggleFormat(_ format: RichTextFormat, _ text: String,
                             _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult? {
        guard let formatter = getFormatter(format) else { return nil }
        return formatter.isFormatApplied(text, selectionStart, selectionEnd)
            ? formatter.removeFormat(text, selectionStart, selectionEnd)
            : formatter.applyFormat(text, selectionStart, selectionEnd)
    }

    /// True if `format` is enabled and surrounds the selection.
    public func isFormatApplied(_ format: RichTextFormat, _ text: String,
                                _ selectionStart: Int, _ selectionEnd: Int) -> Bool {
        getFormatter(format)?.isFormatApplied(text, selectionStart, selectionEnd) ?? false
    }

    /// The enabled formats applied to the selection.
    public func getActiveFormats(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> [RichTextFormat] {
        formatters.filter { $0.1.isFormatApplied(text, selectionStart, selectionEnd) }.map(\.0)
    }

    /// Runs every enabled formatter's preview in turn.
    ///
    /// Android documents this as combining the formatters' spans, but each formatter
    /// receives the previous result's **text** (`result.toString()`), so only the last
    /// formatter's spans survive. Copied (android-bugs #48).
    public func getFormattedPreview(_ text: String) -> AttributedString {
        if formatters.isEmpty { return AttributedString(text) }
        var result = AttributedString(text)
        for (_, formatter) in formatters {
            result = formatter.getFormattedPreview(String(result.characters))
        }
        return result
    }

    /// The formatter for `format`, or `nil` when it is not enabled.
    public func getFormatter(_ format: RichTextFormat) -> (any RichTextFormatter)? {
        formatters.first { $0.0 == format }?.1
    }

    /// Applies a link to `url` over the selection, or `nil` when links are not enabled.
    public func applyLinkFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int,
                                _ url: String) -> FormattedResult? {
        (getFormatter(.link) as? LinkTextFormatter)?.applyFormatWithUrl(text, selectionStart, selectionEnd, url)
    }
}
