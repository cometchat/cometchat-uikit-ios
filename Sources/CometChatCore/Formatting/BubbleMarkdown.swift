import Foundation

/// The URL of a markdown link run, exactly as the markdown wrote it — Android's `URL`
/// string annotation (`CometChatTextBubble.kt:772-778`). Kept as text: the tap adds
/// `https://` when it has no scheme (`:575-577`), so it is not a `URL` yet.
public enum CometChatMarkdownLinkAttribute: AttributedStringKey {
    public typealias Value = String
    public static let name = "CometChatMarkdownLink"
}

/// A message's text as the bubble draws it: markdown blocks, each with the text formatters'
/// runs laid back over its markdown-stripped text — B5 (bubbles.md §2).
///
/// Android's order (`CometChatTextBubble.kt:152-235`, `MarkdownSegments.kt`): the formatters
/// run over the raw text first, markdown is parsed from **their output** so the two sets of
/// offsets line up, and each block's inline markers are then stripped while the formatter
/// runs are re-applied through a position map (`buildSegmentText`, `:603-664`). Ported line
/// for line, defects included; positions are UTF-16 offsets, as on the JVM.
///
/// Core marks, it does not style: markdown formats are ``RichTextFormatsAttribute`` runs and
/// link targets ``CometChatMarkdownLinkAttribute``; a formatter's runs keep whatever
/// attributes the formatter set (the mentions formatter's `CometChatMentionAttribute`, …).
/// Each toolkit turns the marks into its own fonts and colours.
public enum BubbleMarkdown {

    /// What a block is. Android's `RenderedSegment` cases (`MarkdownRenderer.kt`).
    public enum BlockKind: Hashable, Sendable {
        case paragraph
        case codeBlock(language: String)
        case bulletItem
        case orderedItem(number: Int)
        case blockquote
    }

    /// One block and its text. A code block's text is the code as it is — Android hands
    /// `segment.code` straight to the code view, with no inline markdown and no formatter runs
    /// (`MarkdownSegments.kt:126-130`).
    public struct Block: Equatable, Sendable {
        public let kind: BlockKind
        public let text: AttributedString

        public init(kind: BlockKind, text: AttributedString) {
            self.kind = kind
            self.text = text
        }

        /// Code blocks and quotes draw their own container; the other blocks are rows of text.
        /// Android's `isContainer` (`MarkdownSegments.kt:215-217`).
        public var isContainer: Bool {
            switch kind {
            case .codeBlock, .blockquote: true
            case .paragraph, .bulletItem, .orderedItem: false
            }
        }
    }

    /// The blocks of `formatted` — the text formatters' output for the bubble (Android's
    /// `formattedText`; plain text when no formatter ran). `MarkdownSegments.kt:77`, then one
    /// `buildSegmentText` per block.
    public static func blocks(_ formatted: AttributedString) -> [Block] {
        let source = String(formatted.characters)
        return mergeBlockquotes(MarkdownRenderer.parse(source)).map { segment in
            switch segment {
            case .text(let text, _):
                Block(kind: .paragraph, text: segmentText(text, formatted: formatted))
            case .codeBlock(let code, let language):
                Block(kind: .codeBlock(language: language), text: AttributedString(code))
            case .bulletItem(let text, _):
                Block(kind: .bulletItem, text: segmentText(text, formatted: formatted))
            case .orderedItem(let number, let text, _):
                Block(kind: .orderedItem(number: number), text: segmentText(text, formatted: formatted))
            case .blockquote(let text, _):
                Block(kind: .blockquote, text: segmentText(text, formatted: formatted))
            }
        }
    }

    /// Consecutive quote lines as one quote, so a multi-line quote gets one bar. The spans
    /// shift by the joining newline. Android's `mergeBlockquotes` (`MarkdownSegments.kt:223-251`).
    ///
    /// The merged text is what `segmentText` later looks up in the formatter output, where the
    /// lines still carry their `> ` markers — so it is never found there, and a multi-line
    /// quote loses its formatter runs (android-bugs.md, this branch's L125). Copied.
    public static func mergeBlockquotes(_ segments: [MarkdownRenderer.RenderedSegment]) -> [MarkdownRenderer.RenderedSegment] {
        var merged: [MarkdownRenderer.RenderedSegment] = []
        var i = 0
        while i < segments.count {
            guard case .blockquote(let first, let firstSpans) = segments[i] else {
                merged.append(segments[i])
                i += 1
                continue
            }
            var texts = [first]
            var spans = firstSpans
            var j = i + 1
            while j < segments.count, case .blockquote(let next, let nextSpans) = segments[j] {
                // `texts.joinToString("\n").length + 1` — UTF-16, before `next` joins.
                let offset = utf16Count(texts.joined(separator: "\n")) + 1
                texts.append(next)
                spans += nextSpans.map {
                    MarkdownRenderer.InlineSpan(start: $0.start + offset, end: $0.end + offset,
                                                format: $0.format, url: $0.url)
                }
                j += 1
            }
            merged.append(.blockquote(text: texts.joined(separator: "\n"), spans: spans))
            i = j
        }
        return merged
    }

    /// One block's text: its inline markdown stripped and marked, then the formatter runs of
    /// `formatted` laid over it. Android's `buildSegmentText` (`CometChatTextBubble.kt:603-664`):
    ///
    /// 1. The block's raw text is looked up in the formatter output with `indexOf` — the
    ///    **first** occurrence, anywhere in the message. A later block whose text also appears
    ///    earlier takes the earlier position's runs (L126). Copied.
    /// 2. Not found: the stripped text is looked up instead and the runs are laid on with a
    ///    plain offset.
    /// 3. Found: each run overlapping the block is mapped from raw to stripped positions
    ///    through `positionMap`. An end that lands on a stripped marker maps to the position
    ///    before it, so a run closing just before a marker loses its last character —
    ///    `**@Alice**` styles `@Alic` (L127). Copied.
    public static func segmentText(_ raw: String, formatted: AttributedString?) -> AttributedString {
        let (plain, spans) = MarkdownRenderer.parseInline(raw)
        var result = styled(plain, spans)
        guard let formatted else { return result }

        let formattedText = String(formatted.characters)
        let plainLength = utf16Count(plain)
        let runs = formatterRuns(formatted)

        guard let startInFormatted = indexOf(formattedText, raw) else {
            guard let startPlain = indexOf(formattedText, plain) else { return result }
            for run in runs {
                let start = max(run.start - startPlain, 0)
                let end = min(run.end - startPlain, plainLength)
                if start < end { overlay(&result, start, end, run.attributes) }
            }
            return result
        }

        let rawLength = utf16Count(raw)
        let map = positionMap(original: raw, plain: plain)
        let segmentEnd = startInFormatted + rawLength
        for run in runs where run.start < segmentEnd && run.end > startInFormatted {
            let relativeStart = max(run.start - startInFormatted, 0)
            let relativeEnd = min(run.end - startInFormatted, rawLength)
            let plainStart = mapPosition(relativeStart, map, plainLength: plainLength)
            let plainEnd = mapPosition(relativeEnd, map, plainLength: plainLength)
            if plainStart < plainEnd, plainStart >= 0, plainEnd <= plainLength {
                overlay(&result, plainStart, plainEnd, run.attributes)
            }
        }
        return result
    }

    /// For each UTF-16 position of `original`, the position of the same code unit in `plain`,
    /// matched greedily left to right; `-1` where a marker was stripped; the end maps to the
    /// end. Android's `buildPositionMap` (`CometChatTextBubble.kt:673-691`).
    public static func positionMap(original: String, plain: String) -> [Int] {
        let o = Array(original.utf16), p = Array(plain.utf16)
        var map = [Int](repeating: -1, count: o.count + 1)
        var plainIndex = 0, originalIndex = 0
        while originalIndex < o.count && plainIndex < p.count {
            if o[originalIndex] == p[plainIndex] {
                map[originalIndex] = plainIndex
                plainIndex += 1
            }
            originalIndex += 1
        }
        map[o.count] = p.count
        return map
    }

    /// A raw position through the map; an unmapped one takes the nearest mapped position
    /// before it, else 0. Android's `mapPositionUsingMap` (`CometChatTextBubble.kt:696-708`).
    public static func mapPosition(_ position: Int, _ map: [Int], plainLength: Int) -> Int {
        if position < 0 { return -1 }
        if position >= map.count { return plainLength }
        if map[position] >= 0 { return map[position] }
        for i in stride(from: position, through: 0, by: -1) where map[i] >= 0 { return map[i] }
        return 0
    }

    // MARK: - Helpers

    /// Android's `buildStyledText` (`CometChatTextBubble.kt:725-788`) as marks: every span's
    /// format joins the run's `RichTextFormatsAttribute`, a link's URL rides on
    /// `CometChatMarkdownLinkAttribute`. Ranges are clamped to the text; empty ones are skipped.
    private static func styled(_ plain: String, _ spans: [MarkdownRenderer.InlineSpan]) -> AttributedString {
        var out = AttributedString(plain)
        let length = utf16Count(plain)
        for span in spans {
            let start = min(span.start, length), end = min(span.end, length)
            guard start < end, let range = Range(NSRange(location: start, length: end - start), in: out) else { continue }
            for run in out[range].runs {
                var formats = run[RichTextFormatsAttribute.self] ?? []
                formats.insert(span.format)
                out[run.range][RichTextFormatsAttribute.self] = formats
            }
            if span.format == .link, let url = span.url {
                out[range][CometChatMarkdownLinkAttribute.self] = url
            }
        }
        return out
    }

    /// The formatter output's styled ranges — Compose's `spanStyles` — as UTF-16 offsets:
    /// every run that carries an attribute.
    private static func formatterRuns(_ formatted: AttributedString) -> [(start: Int, end: Int, attributes: AttributeContainer)] {
        var out: [(Int, Int, AttributeContainer)] = []
        var offset = 0
        for run in formatted.runs {
            let length = utf16Count(String(formatted[run.range].characters))
            let attributes = run.attributes
            if attributes != AttributeContainer() { out.append((offset, offset + length, attributes)) }
            offset += length
        }
        return out
    }

    /// Compose's `addStyle`: the formatter's attributes over what markdown set.
    private static func overlay(_ text: inout AttributedString, _ start: Int, _ end: Int,
                                _ attributes: AttributeContainer) {
        guard let range = Range(NSRange(location: start, length: end - start), in: text) else { return }
        text[range].mergeAttributes(attributes, mergePolicy: .keepNew)
    }

    /// Kotlin's `String.indexOf(String)`: literal, UTF-16, the first occurrence; `""` is at 0.
    private static func indexOf(_ haystack: String, _ needle: String) -> Int? {
        if needle.isEmpty { return 0 }
        let found = (haystack as NSString).range(of: needle, options: .literal)
        return found.location == NSNotFound ? nil : found.location
    }

    private static func utf16Count(_ s: String) -> Int { (s as NSString).length }
}
