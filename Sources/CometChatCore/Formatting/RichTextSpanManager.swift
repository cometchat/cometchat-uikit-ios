import Foundation

/// The span engine under the rich-text editor — Android's `RichTextSpanManager`
/// (`chatuikit-core/…/core/formatter/RichTextSpanManager.kt`), ported line for line.
///
/// Holds the ``RichTextSpan``s over the editor's plain text, adds and removes formats,
/// moves spans as text is inserted and deleted, merges them, and serialises plain text
/// plus spans to the markdown wire format (`toMarkdown`; markers at `:556-572`). Line
/// formats — lists and blockquotes — are not spans: they live in the text as `- `,
/// `1. `, `> ` prefixes and pass through serialisation unchanged.
///
/// Offsets are UTF-16 code units, as on Android. A reference type, as on Android: the
/// editor state and its controller share one instance.
public final class RichTextSpanManager {

    private var _spans: [RichTextSpan] = []

    /// A snapshot of the spans, sorted by start once normalised.
    public var spans: [RichTextSpan] { _spans }

    /// Creates a manager with no spans.
    public init() {}

    // MARK: - Link URL storage

    /// A link span's start position → its URL. Moved whenever link spans move.
    private var _linkUrlMap: [Int: String] = [:]

    /// A snapshot of the link URL map.
    public var linkUrlMap: [Int: String] { _linkUrlMap }

    /// Stores the URL of the link span starting at `start`.
    public func setLinkUrl(_ start: Int, _ url: String) {
        _linkUrlMap[start] = url
    }

    /// The URL of the link span containing `position`, or `nil`.
    public func getLinkUrlAt(_ position: Int) -> String? {
        guard let linkSpan = findLinkSpanAt(position) else { return nil }
        return _linkUrlMap[linkSpan.start]
    }

    /// The link span containing `position`, or `nil`.
    public func findLinkSpanAt(_ position: Int) -> RichTextSpan? {
        _spans.first { $0.formats.contains(.link) && $0.contains(position) }
    }

    /// Removes the URL of the link span starting at `start`.
    public func removeLinkUrl(_ start: Int) {
        _linkUrlMap.removeValue(forKey: start)
    }

    // MARK: - Format operations

    /// Adds `format` to `start..<end`, splitting and merging overlapping spans.
    public func addFormat(_ start: Int, _ end: Int, _ format: RichTextFormat) {
        if start >= end { return }

        var newSpans: [RichTextSpan] = []

        for span in _spans {
            if !span.overlaps(start, end) {
                newSpans.append(span)
            } else {
                // Part before overlap
                if span.start < start {
                    newSpans.append(RichTextSpan(start: span.start, end: start, formats: span.formats))
                }
                // Overlapping part — add the new format
                let overlapStart = max(span.start, start)
                let overlapEnd = min(span.end, end)
                newSpans.append(RichTextSpan(start: overlapStart, end: overlapEnd,
                                             formats: span.formats.union([format])))
                // Part after overlap
                if span.end > end {
                    newSpans.append(RichTextSpan(start: end, end: span.end, formats: span.formats))
                }
            }
        }

        // Fill gaps in the range not covered by existing spans
        let coveredRanges = Self.stableSorted(
            _spans.filter { $0.overlaps(start, end) }.map { (max($0.start, start), min($0.end, end)) },
            by: { $0.0 })

        var cursor = start
        for (covStart, covEnd) in coveredRanges {
            if cursor < covStart {
                newSpans.append(RichTextSpan(start: cursor, end: covStart, formats: [format]))
            }
            cursor = covEnd
        }
        if cursor < end {
            newSpans.append(RichTextSpan(start: cursor, end: end, formats: [format]))
        }

        _spans = newSpans
        normalize()
    }

    /// Removes `format` from `start..<end`, splitting spans at the boundaries.
    public func removeFormat(_ start: Int, _ end: Int, _ format: RichTextFormat) {
        if start >= end { return }

        var newSpans: [RichTextSpan] = []

        for span in _spans {
            if !span.overlaps(start, end) {
                newSpans.append(span)
            } else {
                // Part before overlap — keep original formats
                if span.start < start {
                    newSpans.append(RichTextSpan(start: span.start, end: start, formats: span.formats))
                }
                // Overlapping part — remove the format
                let overlapStart = max(span.start, start)
                let overlapEnd = min(span.end, end)
                let remaining = span.formats.subtracting([format])
                if !remaining.isEmpty {
                    newSpans.append(RichTextSpan(start: overlapStart, end: overlapEnd, formats: remaining))
                }
                // Part after overlap — keep original formats
                if span.end > end {
                    newSpans.append(RichTextSpan(start: end, end: span.end, formats: span.formats))
                }
            }
        }

        _spans = newSpans
        normalize()
    }

    /// Every format active at `position`.
    public func getFormatsAt(_ position: Int) -> Set<RichTextFormat> {
        var formats = Set<RichTextFormat>()
        for span in _spans where span.contains(position) {
            formats.formUnion(span.formats)
        }
        return formats
    }

    /// The formats covering every character of `start..<end`.
    public func getFormatsInRange(_ start: Int, _ end: Int) -> Set<RichTextFormat> {
        if start >= end { return [] }

        // Collect all formats that appear anywhere in the range
        var candidateFormats = Set<RichTextFormat>()
        for span in _spans where span.overlaps(start, end) {
            candidateFormats.formUnion(span.formats)
        }
        if candidateFormats.isEmpty { return [] }

        // For each candidate, verify it covers the entire range
        return candidateFormats.filter { isFormatCoveringRange(start, end, $0) }
    }

    private func isFormatCoveringRange(_ start: Int, _ end: Int, _ format: RichTextFormat) -> Bool {
        let relevant = Self.stableSorted(
            _spans.filter { $0.overlaps(start, end) && $0.formats.contains(format) }, by: \.start)
        if relevant.isEmpty { return false }

        var cursor = start
        for span in relevant {
            let spanStart = max(span.start, start)
            if spanStart > cursor { return false } // gap
            cursor = max(cursor, min(span.end, end))
        }
        return cursor >= end
    }

    // MARK: - Text edit adjustments

    /// Moves spans for `length` characters inserted at `position`.
    ///
    /// A span ending at `position` is **extended** over the new text — typing at the end of
    /// a bold span continues the bold — except a link, which keeps its boundary. A span
    /// starting at `position` is extended, not shifted, unless it is empty there.
    public func onTextInserted(_ position: Int, _ length: Int) {
        if length <= 0 { return }

        // Shift link URL map keys that are at or after the insertion point
        var shiftedUrls: [Int: String] = [:]
        for (key, url) in _linkUrlMap {
            if key >= position {
                shiftedUrls[key + length] = url
            } else {
                shiftedUrls[key] = url
            }
        }
        _linkUrlMap = shiftedUrls

        var newSpans: [RichTextSpan] = []
        for span in _spans {
            if span.end < position {
                // Span ends strictly before insertion — no change
                newSpans.append(span)
            } else if span.start > position {
                // Span starts strictly after insertion — shift right
                newSpans.append(span.shift(length))
            } else if span.start == position && span.end == position {
                // Empty span at the insertion point — shift right
                newSpans.append(span.shift(length))
            } else if span.start == position {
                // Span starts at insertion point — extend end
                newSpans.append(span.copy(end: span.end + length))
            } else if span.end == position && span.formats.contains(.link) {
                // Links have fixed boundaries — new text after a link is plain.
                newSpans.append(span)
            } else {
                // Span contains or ends at the insertion point — extend end
                newSpans.append(span.copy(end: span.end + length))
            }
        }
        _spans = newSpans
    }

    /// Trims any inline-code span containing the newline at `newlinePosition` so it ends
    /// there: inline code is a single-line format.
    public func splitInlineCodeAtNewline(_ newlinePosition: Int) {
        _spans = _spans.map { span in
            if span.formats.contains(.inlineCode) &&
                span.start < newlinePosition && span.end > newlinePosition {
                span.copy(end: newlinePosition)
            } else {
                span
            }
        }
    }

    /// Moves spans for the text deleted from `start` to `end`: spans inside it go, spans
    /// overlapping it are trimmed.
    public func onTextDeleted(_ start: Int, _ end: Int) {
        if start >= end { return }
        let deleteLength = end - start

        // Adjust link URL map keys for the deletion
        var adjustedUrls: [Int: String] = [:]
        for (key, url) in _linkUrlMap {
            if key >= end {
                adjustedUrls[key - deleteLength] = url
            } else if key >= start {
                // key is within deletion range — remove it
            } else {
                adjustedUrls[key] = url
            }
        }
        _linkUrlMap = adjustedUrls

        var newSpans: [RichTextSpan] = []
        for span in _spans {
            if span.end <= start {
                // Entirely before deletion — no change
                newSpans.append(span)
            } else if span.start >= end {
                // Entirely after deletion — shift left
                newSpans.append(span.shift(-deleteLength))
            } else if span.start >= start && span.end <= end {
                // Entirely within deletion — remove it
            } else if span.start < start && span.end <= end {
                // Overlaps deletion start — trim end
                newSpans.append(span.copy(end: start))
            } else if span.start >= start && span.end > end {
                // Overlaps deletion end — trim start, shift
                newSpans.append(RichTextSpan(start: start, end: span.end - deleteLength, formats: span.formats))
            } else if span.start < start && span.end > end {
                // Contains the entire deletion — shrink
                newSpans.append(span.copy(end: span.end - deleteLength))
            }
        }
        _spans = newSpans
        normalize()
    }

    // MARK: - Serialisation

    /// Serialises `plainText` and the spans to markdown.
    ///
    /// Inline formats wrap their text in markers, closing in reverse priority and opening
    /// in priority order at each position (code block, bold, italic, underline,
    /// strikethrough, inline code, link). A link closes as `](url)` with the URL stored for
    /// its start, `]()` when none is. Runs of whitespace inside a link collapse to one
    /// space. Line formats pass through as the text prefixes they are.
    public func toMarkdown(_ plainText: String) -> String {
        if _spans.isEmpty { return plainText }

        struct FormatEvent: Hashable { let position: Int; let format: RichTextFormat; let isOpen: Bool }

        var events: [FormatEvent] = []
        for span in _spans {
            for format in span.formats where Self.isInlineFormat(format) {
                events.append(FormatEvent(position: span.start, format: format, isOpen: true))
                events.append(FormatEvent(position: span.end, format: format, isOpen: false))
            }
        }

        // Deduplicate events at the same position for the same format
        var seen = Set<FormatEvent>()
        let deduped = Self.stableSorted(
            Self.stableSorted(events.filter { seen.insert($0).inserted }, by: { $0.isOpen ? 0 : 1 }),
            by: \.position)

        // Collect link span ranges for whitespace normalisation
        let linkRanges = _spans.filter { $0.formats.contains(.link) }.map { ($0.start, $0.end) }

        // Build the output by walking through the text and inserting markers
        var sb = ""
        var cursor = 0
        let length = KotlinText.length(plainText)
        var eventsByPos: [Int: [FormatEvent]] = [:]
        for e in deduped { eventsByPos[e.position, default: []].append(e) }
        let positions = eventsByPos.keys.sorted()

        for pos in positions {
            // Append text up to this position
            if pos > cursor {
                let textChunk = KotlinText.substring(plainText, cursor, min(pos, length))
                sb += normalizeIfInLink(textChunk, cursor, linkRanges)
            }
            cursor = pos

            guard let eventsAtPos = eventsByPos[pos] else { continue }
            // Close events first (reverse order of opening), then open events
            let closes = Self.stableSorted(eventsAtPos.filter { !$0.isOpen },
                                           by: { -Self.formatPriority($0.format) })
            let opens = Self.stableSorted(eventsAtPos.filter { $0.isOpen },
                                          by: { Self.formatPriority($0.format) })

            for e in closes {
                if e.format == .link {
                    // Find the link span that ends at this position to get its URL
                    let linkSpan = _spans.first { $0.formats.contains(.link) && $0.end == pos }
                    let url = linkSpan.flatMap { _linkUrlMap[$0.start] } ?? ""
                    sb += "](\(url))"
                } else {
                    sb += Self.closingMarker(e.format)
                }
            }
            for e in opens {
                sb += Self.openingMarker(e.format)
            }
        }

        // Append remaining text
        if cursor < length {
            let textChunk = KotlinText.substring(plainText, cursor)
            sb += normalizeIfInLink(textChunk, cursor, linkRanges)
        }

        return sb
    }

    /// Parses markdown into plain text and spans, storing any link URLs found.
    ///
    /// A single pass: every pattern's matches, sorted by start, overlaps dropped — so
    /// nested markers are not parsed.
    public func fromMarkdown(_ markdown: String) -> (String, [RichTextSpan]) {
        var plainBuilder = ""
        var plainLength = 0
        var parsedSpans: [RichTextSpan] = []

        let remaining = markdown

        struct InlinePattern { let regex: KotlinRegex; let format: RichTextFormat; let openLen: Int; let closeLen: Int }
        let patterns = [
            InlinePattern(regex: KotlinRegex("```([\\s\\S]*?)```"), format: .codeBlock, openLen: 3, closeLen: 3),
            InlinePattern(regex: KotlinRegex("\\*\\*(\(KotlinRegex.dot)+?)\\*\\*"), format: .bold, openLen: 2, closeLen: 2),
            InlinePattern(regex: KotlinRegex("~~(\(KotlinRegex.dot)+?)~~"), format: .strikethrough, openLen: 2, closeLen: 2),
            InlinePattern(regex: KotlinRegex("<u>(\(KotlinRegex.dot)+?)</u>"), format: .underline, openLen: 3, closeLen: 4),
            // The shared word-boundary rule, not Android's `(?<!_)_([^_]+)_(?!_)` (L306).
            InlinePattern(regex: KotlinRegex.underscoreItalic, format: .italic, openLen: 1, closeLen: 1),
            InlinePattern(regex: KotlinRegex("`([^`]+)`"), format: .inlineCode, openLen: 1, closeLen: 1),
            InlinePattern(regex: Self.linkRegex, format: .link, openLen: 0, closeLen: 0),
        ]

        struct Match { let start: Int; let end: Int; let format: RichTextFormat; let contentStart: Int; let contentEnd: Int }

        var allMatches: [Match] = []
        for p in patterns {
            for m in p.regex.findAll(remaining) {
                allMatches.append(Match(start: m.start, end: m.end, format: p.format,
                                        contentStart: m.start + p.openLen, contentEnd: m.end - p.closeLen))
            }
        }

        // Sort by start position, remove overlapping
        let sorted = Self.stableSorted(allMatches, by: \.start)
        var filtered: [Match] = []
        var lastEnd = 0
        for m in sorted where m.start >= lastEnd {
            filtered.append(m)
            lastEnd = m.end
        }

        // Build plain text and spans
        var srcCursor = 0
        for m in filtered {
            // Text before this match
            if m.start > srcCursor {
                let chunk = KotlinText.substring(remaining, srcCursor, m.start)
                plainBuilder += chunk
                plainLength += KotlinText.length(chunk)
            }
            // Content of the match (without markers)
            let content: String
            if m.format == .link {
                // For links, the display text (group 1)
                content = Self.linkRegex.find(KotlinText.substring(remaining, m.start, m.end))?.groups[1]
                    ?? KotlinText.substring(remaining, m.contentStart, m.contentEnd)
            } else {
                content = KotlinText.substring(remaining, m.contentStart, m.contentEnd)
            }
            let spanStart = plainLength
            plainBuilder += content
            plainLength += KotlinText.length(content)
            let spanEnd = plainLength
            if spanEnd > spanStart {
                parsedSpans.append(RichTextSpan(start: spanStart, end: spanEnd, formats: [m.format]))
                // For links, also extract and store the URL
                if m.format == .link {
                    let url = Self.linkRegex.find(KotlinText.substring(remaining, m.start, m.end))?.groups[2] ?? ""
                    if !url.isEmpty {
                        _linkUrlMap[spanStart] = url
                    }
                }
            }
            srcCursor = m.end
        }
        // Remaining text
        if srcCursor < KotlinText.length(remaining) {
            plainBuilder += KotlinText.substring(remaining, srcCursor)
        }

        return (plainBuilder, parsedSpans)
    }

    // MARK: - Normalisation

    /// Drops empty spans, sorts by start, and merges adjacent spans with identical formats.
    public func normalize() {
        // Remove empty spans
        _spans.removeAll { $0.isEmpty || $0.formats.isEmpty }
        // Sort by start
        _spans = Self.stableSorted(_spans, by: \.start)
        // Merge adjacent spans with same formats
        var merged: [RichTextSpan] = []
        for span in _spans {
            if let last = merged.last, last.end == span.start, last.formats == span.formats {
                merged[merged.count - 1] = last.copy(end: span.end)
            } else {
                merged.append(span)
            }
        }
        _spans = merged
    }

    /// Removes every span and link URL.
    public func clear() {
        _spans.removeAll()
        _linkUrlMap.removeAll()
    }

    // MARK: - Helpers

    static let linkRegex = KotlinRegex("\\[([^\\]]+)\\]\\(([^)]+)\\)")

    static func isInlineFormat(_ format: RichTextFormat) -> Bool {
        switch format {
        case .bold, .italic, .underline, .strikethrough, .inlineCode, .codeBlock, .link: true
        case .bulletList, .orderedList, .blockquote: false
        }
    }

    /// Collapses runs of whitespace to one space when the chunk lies inside a link.
    private func normalizeIfInLink(_ textChunk: String, _ chunkStart: Int, _ linkRanges: [(Int, Int)]) -> String {
        let chunkEnd = chunkStart + KotlinText.length(textChunk)
        let isInLink = linkRanges.contains { chunkStart >= $0.0 && chunkEnd <= $0.1 }
        return isInLink ? Self.multipleSpaces.replaceAll(textChunk, with: " ") : textChunk
    }

    private static let multipleSpaces = KotlinRegex("\(KotlinRegex.space){2,}")

    /// Nesting order, lower is outermost.
    private static func formatPriority(_ format: RichTextFormat) -> Int {
        switch format {
        case .codeBlock: 0
        case .bold: 1
        case .italic: 2
        case .underline: 3
        case .strikethrough: 4
        case .inlineCode: 5
        case .link: 6
        default: 10
        }
    }

    private static func openingMarker(_ format: RichTextFormat) -> String {
        switch format {
        case .bold: "**"
        case .italic: "_"
        case .underline: "<u>"
        case .strikethrough: "~~"
        case .inlineCode: "`"
        case .codeBlock: "```\n"
        case .link: "["
        default: ""
        }
    }

    private static func closingMarker(_ format: RichTextFormat) -> String {
        switch format {
        case .bold: "**"
        case .italic: "_"
        case .underline: "</u>"
        case .strikethrough: "~~"
        case .inlineCode: "`"
        case .codeBlock: "\n```"
        case .link: "]"
        default: ""
        }
    }

    /// Kotlin's `sortedBy`, which is stable; Swift's `sort` does not promise to be.
    static func stableSorted<T, K: Comparable>(_ items: [T], by key: (T) -> K) -> [T] {
        items.enumerated()
            .sorted { a, b in
                let ka = key(a.element), kb = key(b.element)
                return ka != kb ? ka < kb : a.offset < b.offset
            }
            .map(\.element)
    }
}
