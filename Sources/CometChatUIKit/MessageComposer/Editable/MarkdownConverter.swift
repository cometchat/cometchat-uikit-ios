import Foundation
import CometChatCore

/// The View toolkit's `MarkdownConverter` (`chatuikit-kotlin/…/shared/spans/MarkdownConverter.kt`,
/// "MDC"): the composer's spans to markdown on send, and markdown back to spans for the
/// edit prefill. Plan §3.2 — Android keeps it in the View toolkit, so the UIKit toolkit
/// keeps it; Compose has no `fromMarkdown`.
@MainActor
enum MarkdownConverter {

    /// `INLINE_DELIMITERS` (MDC:31-37).
    static let inlineDelimiters: [RichTextFormat: (open: String, close: String)] = [
        .bold: ("**", "**"),
        .italic: ("_", "_"),
        .strikethrough: ("~~", "~~"),
        .underline: ("<u>", "</u>"),
        .inlineCode: ("`", "`"),
    ]

    /// `INLINE_FORMAT_ORDER` (MDC:43-49) — outermost first.
    static let inlineFormatOrder: [RichTextFormat] = [.bold, .italic, .strikethrough, .underline, .inlineCode]

    // MARK: - toMarkdown (MDC:61-127)

    static func toMarkdown(_ e: ComposerEditable) -> String {
        if e.isEmpty { return "" }
        let text = e.string as NSString
        let lines = splitIntoLines(e)
        var result = ""
        var i = 0
        while i < lines.count {
            let (lineStart, lineEnd) = lines[i]
            if let codeBlock = findBlockSpan(e, lineStart, lineEnd, .codeBlock) {
                let cbEnd = e.spanEnd(codeBlock)
                result += "```\n"
                var j = i
                while j < lines.count {
                    let cbLine = lines[j]
                    if cbLine.0 >= cbEnd { break }
                    result += text.substring(with: NSRange(location: cbLine.0, length: cbLine.1 - cbLine.0))
                    j += 1
                    if j < lines.count && lines[j].0 < cbEnd { result += "\n" }
                }
                result += "\n```"
                i = j
                if i < lines.count { result += "\n" }
                continue
            }

            let bullet = findBlockSpan(e, lineStart, lineEnd, .bulletList)
            let ordered = findBlockSpan(e, lineStart, lineEnd, .orderedList)
            let quote = findBlockSpan(e, lineStart, lineEnd, .blockquote)
            if bullet != nil {
                result += "- " + convertInlineSpans(e, lineStart, lineEnd)
            } else if let ordered {
                let number = (ordered as? NumberedListFormatSpan)?.number ?? 1
                result += "\(number). " + convertInlineSpans(e, lineStart, lineEnd)
            } else if quote != nil {
                result += "> " + convertInlineSpans(e, lineStart, lineEnd)
            } else {
                result += convertInlineSpans(e, lineStart, lineEnd)
            }
            i += 1
            if i < lines.count { result += "\n" }
        }
        return result
    }

    /// `convertInlineSpans` (MDC:135-209).
    private static func convertInlineSpans(_ e: ComposerEditable, _ start: Int, _ end: Int) -> String {
        let text = e.string as NSString
        let spans = e.spans(start, end, RichTextFormatSpan.self).filter {
            inlineDelimiters[$0.formatType] != nil || $0.formatType == .link
        }
        if spans.isEmpty { return text.substring(with: NSRange(location: start, length: end - start)) }

        struct Event {
            let position: Int
            let isOpen: Bool
            let format: RichTextFormat
            let span: RichTextFormatSpan
        }
        var events: [Event] = []
        for span in spans {
            let s = max(e.spanStart(span), start)
            let t = min(e.spanEnd(span), end)
            if s >= t { continue }
            events.append(Event(position: s, isOpen: true, format: span.formatType, span: span))
            events.append(Event(position: t, isOpen: false, format: span.formatType, span: span))
        }
        // Kotlin's sortWith is stable; so is this, by index.
        events = events.enumerated().sorted { a, b in
            let x = a.element, y = b.element
            if x.position != y.position { return x.position < y.position }
            let xo = x.isOpen ? 1 : 0, yo = y.isOpen ? 1 : 0
            if xo != yo { return xo < yo }
            let xf = formatOrder(x.format), yf = formatOrder(y.format)
            if xf != yf { return xf < yf }
            return a.offset < b.offset
        }.map(\.element)

        var result = ""
        var cursor = start
        for event in events {
            if event.position > cursor {
                result += text.substring(with: NSRange(location: cursor, length: event.position - cursor))
                cursor = event.position
            }
            if event.format == .link {
                if event.isOpen {
                    result += "["
                } else {
                    result += "](" + ((event.span as? LinkFormatSpan)?.url ?? "") + ")"
                }
            } else if let delimiters = inlineDelimiters[event.format] {
                result += event.isOpen ? delimiters.open : delimiters.close
            }
        }
        if cursor < end { result += text.substring(with: NSRange(location: cursor, length: end - cursor)) }
        return result
    }

    private static func formatOrder(_ format: RichTextFormat) -> Int {
        inlineFormatOrder.firstIndex(of: format) ?? 100
    }

    // MARK: - fromMarkdown (MDC:223-373)

    /// Parses markdown into text with format spans, through Core's `MarkdownRenderer`.
    static func fromMarkdown(_ markdown: String) -> ComposerEditable {
        let builder = ComposerEditable("")
        if markdown.isEmpty { return builder }
        let segments = MarkdownRenderer.parse(markdown)
        for (index, segment) in segments.enumerated() {
            if index > 0 && !builder.isEmpty { builder.append("\n") }
            switch segment {
            case let .text(text, _):
                let (plain, spans) = MarkdownRenderer.parseInline(text)
                let start = builder.length
                builder.append(plain)
                applyInlineSpans(builder, start, spans)
            case let .codeBlock(code, _):
                let start = builder.length
                builder.append(code)
                builder.setSpan(CodeBlockFormatSpan(), start, builder.length, .exclusiveExclusive)
            case let .bulletItem(text, _):
                let (plain, spans) = MarkdownRenderer.parseInline(text)
                let start = builder.length
                builder.append(plain)
                builder.setSpan(BulletListFormatSpan(), start, builder.length, .exclusiveExclusive)
                applyInlineSpans(builder, start, spans)
            case let .orderedItem(number, text, _):
                let (plain, spans) = MarkdownRenderer.parseInline(text)
                let start = builder.length
                builder.append(plain)
                builder.setSpan(NumberedListFormatSpan(number), start, builder.length, .exclusiveExclusive)
                applyInlineSpans(builder, start, spans)
            case let .blockquote(text, _):
                let (plain, spans) = MarkdownRenderer.parseInline(text)
                let start = builder.length
                builder.append(plain)
                builder.setSpan(BlockquoteFormatSpan(), start, builder.length, .exclusiveExclusive)
                applyInlineSpans(builder, start, spans)
            }
        }
        return builder
    }

    /// `text`'s inline markdown — bold, italic, underline, strikethrough, inline code and links —
    /// as text with format spans, through Core's `MarkdownRenderer.parseInline`, the parser the
    /// bubble and ``fromMarkdown(_:)`` use. Line prefixes and code fences stay as typed: they
    /// mean a block only at the start of a line, and a paste can land anywhere in one.
    static func fromInlineMarkdown(_ text: String) -> ComposerEditable {
        let (plain, spans) = MarkdownRenderer.parseInline(text)
        let builder = ComposerEditable(plain)
        applyInlineSpans(builder, 0, spans)
        return builder
    }

    /// `applyInlineSpans` (MDC:344-359).
    private static func applyInlineSpans(_ builder: ComposerEditable, _ segmentStart: Int,
                                         _ spans: [MarkdownRenderer.InlineSpan]) {
        for inline in spans {
            let s = segmentStart + inline.start
            let t = segmentStart + inline.end
            if s < 0 || t > builder.length || s >= t { continue }
            let span: RichTextFormatSpan = inline.format == .link
                ? LinkFormatSpan(inline.url ?? "")
                : EditableSpanManager.createSpan(inline.format)
            builder.setSpan(span, s, t, .exclusiveExclusive)
        }
    }

    // MARK: - Helpers (MDC:381-444)

    /// `splitIntoLines` — `(start, end)` per line, without its newline; a trailing newline
    /// gives an empty last line.
    static func splitIntoLines(_ e: ComposerEditable) -> [(Int, Int)] {
        var lines: [(Int, Int)] = []
        var start = 0
        for i in 0..<e.length where e.isChar(i, "\n") {
            lines.append((start, i))
            start = i + 1
        }
        if start <= e.length { lines.append((start, e.length)) }
        return lines
    }

    private static func findBlockSpan(_ e: ComposerEditable, _ lineStart: Int, _ lineEnd: Int,
                                      _ format: RichTextFormat) -> RichTextFormatSpan? {
        for span in e.spans(lineStart, lineEnd, RichTextFormatSpan.self) where span.formatType == format {
            if e.spanStart(span) < lineEnd && e.spanEnd(span) > lineStart { return span }
        }
        return nil
    }
}
