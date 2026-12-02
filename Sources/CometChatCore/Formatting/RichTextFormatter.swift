import Foundation

/// A formatter for one markdown format over raw markdown text — Android's
/// `RichTextFormatter` (`chatuikit-core/…/core/formatter/RichTextFormatter.kt`).
///
/// Each implementation wraps or unwraps a selection in its markers, reports whether they
/// surround it, and renders a preview. These string-level formatters and
/// ``RichTextFormatterManager`` are public API on Android that neither Android toolkit
/// calls — the composers use ``RichTextEditorController`` — and are ported for parity.
///
/// Offsets are UTF-16 code units. Android's preview is a `SpannableString`; here it is an
/// `AttributedString` whose runs carry a ``RichTextPreviewSpan`` in
/// ``RichTextPreviewSpanAttribute`` — Android's span object as a value, since Core has
/// no fonts or colours.
public protocol RichTextFormatter {

    /// The format this formatter handles.
    var formatType: RichTextFormat { get }

    /// The marker that opens the format, e.g. `**`.
    var markdownPrefix: String { get }

    /// The marker that closes the format, e.g. `**`.
    var markdownSuffix: String { get }

    /// Wraps the selection in the markers.
    func applyFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult

    /// Removes the markers around the selection.
    func removeFormat(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> FormattedResult

    /// True if the markers surround the selection.
    func isFormatApplied(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> Bool

    /// The text with this format's markers removed and its spans applied.
    func getFormattedPreview(_ text: String) -> AttributedString
}

/// What one span of a formatter's preview is — the Android span object it stands for.
/// Colours are ARGB, as Android's `@ColorInt`; sizes are Android's pixel values.
public enum RichTextPreviewSpan: Hashable, Sendable {
    /// `StyleSpan(Typeface.BOLD)`.
    case bold
    /// `StyleSpan(Typeface.ITALIC)`.
    case italic
    /// `UnderlineSpan`.
    case underline
    /// `StrikethroughSpan`.
    case strikethrough
    /// `BackgroundColorSpan(backgroundColor)` and `TypefaceSpan("monospace")`, on inline
    /// code and code blocks.
    case code(backgroundColor: UInt32)
    /// `URLSpan(url)`.
    case link(url: String)
    /// `BulletSpan(gapWidth)`, or `BulletSpan(gapWidth, color)` when a colour is set.
    case bullet(gapWidth: Int, color: UInt32?)
    /// `LeadingMarginSpan.Standard(margin)`, on ordered-list items.
    case leadingMargin(Int)
    /// `QuoteSpan(color)`.
    case quote(color: UInt32)
}

/// The ``RichTextPreviewSpan`` applied to a run of a formatter's preview.
public enum RichTextPreviewSpanAttribute: AttributedStringKey {
    /// The span the run carries.
    public typealias Value = RichTextPreviewSpan
    /// The attribute's name, `CometChatRichTextPreviewSpan`.
    public static let name = "CometChatRichTextPreviewSpan"
}

// MARK: - Shared by the formatters

/// The bounds handling and marker logic Android's formatters each repeat verbatim.
enum RichTextFormatterSupport {

    /// Android's clamp to `0...length` and swap into ascending order.
    static func bounds(_ text: String, _ selectionStart: Int, _ selectionEnd: Int) -> (Int, Int) {
        let length = KotlinText.length(text)
        let safeStart = min(max(selectionStart, 0), length)
        let safeEnd = min(max(selectionEnd, 0), length)
        return safeStart <= safeEnd ? (safeStart, safeEnd) : (safeEnd, safeStart)
    }

    /// `applyFormat` for a formatter whose markers simply wrap the selection.
    static func wrap(_ text: String, _ selectionStart: Int, _ selectionEnd: Int,
                     prefix: String, suffix: String) -> FormattedResult {
        let (start, end) = bounds(text, selectionStart, selectionEnd)
        let selectedText = KotlinText.substring(text, start, end)
        let newText = KotlinText.replaceRange(text, start, end, prefix + selectedText + suffix)
        let prefixLength = KotlinText.length(prefix)
        return FormattedResult(text: newText, newSelectionStart: start + prefixLength,
                               newSelectionEnd: end + prefixLength)
    }

    /// `removeFormat` for a formatter whose markers sit immediately around the selection.
    static func unwrap(_ text: String, _ selectionStart: Int, _ selectionEnd: Int,
                       prefix: String, suffix: String) -> FormattedResult {
        let (start, end) = bounds(text, selectionStart, selectionEnd)
        if surrounds(text, start, end, prefix: prefix, suffix: suffix) {
            let beforeStart = max(0, start - KotlinText.length(prefix))
            let afterEnd = min(KotlinText.length(text), end + KotlinText.length(suffix))
            let newText = KotlinText.removeRange(KotlinText.removeRange(text, end, afterEnd), beforeStart, start)
            return FormattedResult(text: newText, newSelectionStart: beforeStart,
                                   newSelectionEnd: end - KotlinText.length(prefix))
        }
        // No formatting to remove
        return FormattedResult(text: text, newSelectionStart: start, newSelectionEnd: end)
    }

    /// `isFormatApplied` for the same formatters.
    static func isWrapped(_ text: String, _ selectionStart: Int, _ selectionEnd: Int,
                          prefix: String, suffix: String) -> Bool {
        let (start, end) = bounds(text, selectionStart, selectionEnd)
        return surrounds(text, start, end, prefix: prefix, suffix: suffix)
    }

    private static func surrounds(_ text: String, _ start: Int, _ end: Int, prefix: String, suffix: String) -> Bool {
        let beforeStart = max(0, start - KotlinText.length(prefix))
        let afterEnd = min(KotlinText.length(text), end + KotlinText.length(suffix))
        return beforeStart < start && end < afterEnd &&
            KotlinText.substring(text, beforeStart, start) == prefix &&
            KotlinText.substring(text, end, afterEnd) == suffix
    }

    /// Android's preview loop: each match of `regex` is replaced by `replacement(match)`
    /// and `span(match)` covers the replacement's `spanLength(match)` units. Positions are
    /// found in the original text and shifted by what earlier matches removed.
    static func preview(_ text: String, _ regex: KotlinRegex,
                        replacement: (KotlinRegex.Match) -> String,
                        span: (KotlinRegex.Match) -> RichTextPreviewSpan) -> AttributedString {
        var display = text
        var spans: [(Int, Int, RichTextPreviewSpan)] = []
        var offset = 0
        for match in regex.findAll(text) {
            let start = match.start - offset
            let end = match.end - offset
            let content = replacement(match)
            display = KotlinText.replaceRange(display, start, end, content)
            spans.append((start, start + KotlinText.length(content), span(match)))
            offset += KotlinText.length(match.groups[0]) - KotlinText.length(content)
        }
        var result = AttributedString(display)
        let length = KotlinText.length(display)
        for (start, end, value) in spans where start >= 0 && end <= length {
            // A zero-length span has no run to carry it; Android's has no visible effect.
            guard start < end, let range = Range(NSRange(location: start, length: end - start), in: result)
            else { continue }
            result[range][RichTextPreviewSpanAttribute.self] = value
        }
        return result
    }

    /// The per-line list/quote prefix logic of `applyFormat`.
    static func prefixLines(_ text: String, _ selectionStart: Int, _ selectionEnd: Int, prefix: String,
                            transform: ([String]) -> [String]) -> FormattedResult {
        let (start, end) = bounds(text, selectionStart, selectionEnd)
        // If no selection, insert at cursor position
        if start == end {
            let newText = KotlinText.insert(text, start, prefix)
            let caret = start + KotlinText.length(prefix)
            return FormattedResult(text: newText, newSelectionStart: caret, newSelectionEnd: caret)
        }
        return replaceLines(text, start, end, transform: transform)
    }

    /// The per-line logic of `removeFormat` for lists and quotes.
    static func unprefixLines(_ text: String, _ selectionStart: Int, _ selectionEnd: Int,
                              transform: ([String]) -> [String]) -> FormattedResult {
        let (start, end) = bounds(text, selectionStart, selectionEnd)
        // If no selection, return unchanged
        if start == end {
            return FormattedResult(text: text, newSelectionStart: start, newSelectionEnd: end)
        }
        return replaceLines(text, start, end, transform: transform)
    }

    /// The per-line logic of `isFormatApplied` for lists and quotes.
    static func allLines(_ text: String, _ selectionStart: Int, _ selectionEnd: Int,
                         _ predicate: (String) -> Bool) -> Bool {
        let (start, end) = bounds(text, selectionStart, selectionEnd)
        // If no selection, return false
        if start == end { return false }
        return KotlinText.split(KotlinText.substring(text, start, end), "\n").allSatisfy(predicate)
    }

    private static func replaceLines(_ text: String, _ start: Int, _ end: Int,
                                     transform: ([String]) -> [String]) -> FormattedResult {
        let selectedText = KotlinText.substring(text, start, end)
        let replaced = transform(KotlinText.split(selectedText, "\n")).joined(separator: "\n")
        let newText = KotlinText.replaceRange(text, start, end, replaced)
        return FormattedResult(text: newText, newSelectionStart: start,
                               newSelectionEnd: start + KotlinText.length(replaced))
    }
}
