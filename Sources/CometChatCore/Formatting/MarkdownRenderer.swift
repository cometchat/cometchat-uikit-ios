import Foundation

/// Parses the Kit's markdown wire format into block segments with inline spans —
/// Android's `MarkdownRenderer` (`chatuikit-core/.../core/formatter/MarkdownRenderer.kt`),
/// ported line for line.
///
/// **Positions are UTF-16 offsets**, as they are on Android (Kotlin strings are UTF-16).
/// An `InlineSpan` therefore indexes the plain text's `utf16` view; use
/// `Range(NSRange(location:length:), in:)` to address a Swift string or `AttributedString`.
///
/// The regular expressions keep Java's ASCII meaning of `\w` and `\d`: ICU's are
/// Unicode-aware, so they are spelled out as ASCII classes to parse exactly what
/// Android parses.
public enum MarkdownRenderer {

    public enum RenderedSegment: Equatable, Sendable {
        case text(text: String, spans: [InlineSpan] = [])
        case codeBlock(code: String, language: String = "")
        case bulletItem(text: String, spans: [InlineSpan] = [])
        case orderedItem(number: Int, text: String, spans: [InlineSpan] = [])
        case blockquote(text: String, spans: [InlineSpan] = [])
    }

    public struct InlineSpan: Equatable, Sendable {
        public let start: Int
        public let end: Int
        public let format: RichTextFormat
        public let url: String?

        public init(start: Int, end: Int, format: RichTextFormat, url: String? = nil) {
            self.start = start
            self.end = end
            self.format = format
            self.url = url
        }
    }

    // MARK: Blocks

    /// Android's `parse`.
    public static func parse(_ markdown: String) -> [RenderedSegment] {
        if isBlank(markdown) { return [.text(text: "")] }
        let source = markdown as NSString
        var segments: [RenderedSegment] = []
        var cursor = 0
        for match in codeBlock.matches(in: markdown, range: NSRange(location: 0, length: source.length)) {
            if match.range.location > cursor {
                let before = trimEnd(source.substring(with: NSRange(location: cursor, length: match.range.location - cursor)))
                if !before.isEmpty { segments.append(contentsOf: parseBlocks(before)) }
            }
            segments.append(.codeBlock(code: group(match, 2, in: source), language: group(match, 1, in: source)))
            cursor = match.range.location + match.range.length
        }
        if cursor < source.length {
            let remaining = trimStart(source.substring(from: cursor))
            if !remaining.isEmpty { segments.append(contentsOf: parseBlocks(remaining)) }
        }
        return segments
    }

    private static func parseBlocks(_ text: String) -> [RenderedSegment] {
        var segments: [RenderedSegment] = []
        var paragraph = ""
        func flush() {
            if !paragraph.isEmpty {
                segments.append(.text(text: paragraph, spans: parseInlineSpans(paragraph)))
                paragraph = ""
            }
        }
        for line in text.components(separatedBy: "\n") {
            let ns = line as NSString
            if let m = ordered.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) {
                flush()
                // Kotlin's `toIntOrNull() ?: 1`: an unparsable (overflowing) number reads as 1.
                let number = Int(group(m, 1, in: ns)) ?? 1
                let content = group(m, 2, in: ns)
                segments.append(.orderedItem(number: number, text: content, spans: parseInlineSpans(content)))
                continue
            }
            if ns.hasPrefix("- ") {   // UTF-16, as Kotlin: a combining mark after the space must not hide the marker
                flush()
                let content = ns.substring(from: 2)
                segments.append(.bulletItem(text: content, spans: parseInlineSpans(content)))
                continue
            }
            if ns.hasPrefix("> ") {
                flush()
                let content = ns.substring(from: 2)
                segments.append(.blockquote(text: content, spans: parseInlineSpans(content)))
                continue
            }
            if !paragraph.isEmpty { paragraph += "\n" }
            paragraph += line
        }
        flush()
        return segments
    }

    // MARK: Inline

    /// Android's `parseInlineSpans`.
    public static func parseInlineSpans(_ text: String) -> [InlineSpan] {
        parseInline(text).spans
    }

    /// Android's `parseInline`: strips the inline markers and returns the plain text with
    /// the spans that applied, positioned in the plain text.
    ///
    /// Android runs a first stripping loop whose result it discards before returning
    /// `parseInlineClean`; only the returned value is observable, so only that is ported.
    public static func parseInline(_ text: String) -> (plain: String, spans: [InlineSpan]) {
        if text.isEmpty { return (text, []) }

        struct RawSpan { var start: Int; var end: Int; let format: RichTextFormat; let url: String? }
        var rawSpans: [RawSpan] = []
        var current = text

        while true {
            let ns = current as NSString
            let whole = NSRange(location: 0, length: ns.length)
            // The leftmost match across all patterns; on a tie the earlier pattern wins.
            var best: (match: NSTextCheckingResult, pattern: InlinePattern)?
            for pattern in inlinePatterns {
                let first = pattern.skipsBareURLs
                    ? firstMatchOutsideBareURLs(pattern.regex, in: current)
                    : pattern.regex.firstMatch(in: current, range: whole)
                if let m = first, best == nil || m.range.location < best!.match.range.location {
                    best = (m, pattern)
                }
            }
            guard let (match, pattern) = best else { break }

            let matchStart = match.range.location
            let matchEnd = match.range.location + match.range.length
            let content = group(match, 1, in: ns)
            let url = pattern.urlGroup.map { group(match, $0, in: ns) }

            let openLen: Int
            let closeLen: Int
            if pattern.format == .link {
                openLen = 1
                closeLen = matchEnd - (matchStart + 1 + (content as NSString).length)
            } else {
                openLen = pattern.openLen
                closeLen = pattern.closeLen
            }
            let innerText = ns.substring(with: NSRange(location: matchStart + openLen,
                                                       length: matchEnd - closeLen - matchStart - openLen))
            let innerLength = (innerText as NSString).length
            current = ns.substring(to: matchStart) + innerText + ns.substring(from: matchEnd)

            // Shift what was recorded earlier past the removed markers — Android's
            // adjustment, including its equality case for the open marker.
            let openRemovalPos = matchStart
            let closeRemovalPos = matchStart + innerLength
            for i in rawSpans.indices {
                if rawSpans[i].start > openRemovalPos { rawSpans[i].start -= openLen }
                if rawSpans[i].end > openRemovalPos { rawSpans[i].end -= openLen }
                if rawSpans[i].start > closeRemovalPos { rawSpans[i].start -= closeLen }
                if rawSpans[i].end > closeRemovalPos { rawSpans[i].end -= closeLen }
            }
            if innerLength > 0 {
                rawSpans.append(RawSpan(start: matchStart, end: matchStart + innerLength,
                                        format: pattern.format, url: url))
            }
        }
        return (current, rawSpans.map { InlineSpan(start: $0.start, end: $0.end, format: $0.format, url: $0.url) })
    }

    // MARK: - Patterns

    private struct InlinePattern {
        let regex: NSRegularExpression
        let format: RichTextFormat
        let openLen: Int
        let closeLen: Int
        var urlGroup: Int? = nil
        /// A match with a delimiter inside a bare URL is not a marker — ``underscoreItalicPattern``.
        var skipsBareURLs = false
    }

    // `try!` on literals: a malformed pattern is a programming error caught by the tests.
    private static let codeBlock = try! NSRegularExpression(pattern: "```([A-Za-z0-9_]*)\\n([\\s\\S]*?)\\n?```")
    private static let ordered = try! NSRegularExpression(pattern: "^([0-9]+)\\. (.*)$")
    private static let inlinePatterns: [InlinePattern] = [
        InlinePattern(regex: try! NSRegularExpression(pattern: "\\*\\*(.+?)\\*\\*"), format: .bold, openLen: 2, closeLen: 2),
        InlinePattern(regex: try! NSRegularExpression(pattern: "~~(.+?)~~"), format: .strikethrough, openLen: 2, closeLen: 2),
        InlinePattern(regex: try! NSRegularExpression(pattern: "<u>(.+?)</u>"), format: .underline, openLen: 3, closeLen: 4),
        InlinePattern(regex: try! NSRegularExpression(pattern: underscoreItalicPattern), format: .italic, openLen: 1, closeLen: 1,
                      skipsBareURLs: true),
        InlinePattern(regex: try! NSRegularExpression(pattern: "`([^`]+)`"), format: .inlineCode, openLen: 1, closeLen: 1),
        InlinePattern(regex: try! NSRegularExpression(pattern: "\\[([^\\]]+)\\]\\(([^)]+)\\)"), format: .link, openLen: 0, closeLen: 0, urlGroup: 2),
    ]

    // MARK: - Underscore italic

    /// `_italic_`, as every parser in the Kit reads it: this renderer, the composer's span
    /// manager (`fromMarkdown`), its typing shortcut and the italic formatter's preview.
    ///
    /// **Deviation from Android** (messagelist android-bugs.md L306). Android's pattern,
    /// `(?<!_)_([^_]+)_(?!_)` in all five of its copies, takes *any* lone pair of underscores as
    /// markers, so an underscore between two word characters — `snake_case`, a link label
    /// `[drive_link](…)`, a Google Drive URL's `?usp=drive_link` — is deleted as soon as the text
    /// holds a second one: `[drive_link](u) and my_file` reads "drivelink and myfile". Here the
    /// delimiters sit on a word boundary, CommonMark's rule for `_` and v5's
    /// (`RichTextFormatterManager.swift`, `(?<![\w/])_([^_]+)_(?!\w)`):
    ///
    /// - the opener is not preceded, and the closer not followed, by a letter, combining mark,
    ///   digit or underscore — so `__x__` is still not italic, as on Android (the Kit has no
    ///   `__bold__`);
    /// - an underscore *between* two such characters inside the content is text, so `_snake_case_`
    ///   is "snake_case" in italic rather than "snake" and a stray `case_`.
    ///
    /// Word characters are Unicode (`\p{L}\p{M}\p{N}`), not Java's ASCII `\w`: `café_menu`
    /// is as much one word as `cafe_menu`.
    static let underscoreItalicPattern =
        "(?<!" + wordOrUnderscore + ")_((?:[^_]|(?<=" + word + ")_(?=" + word + "))+)_(?!" + wordOrUnderscore + ")"

    private static let word = "[\\p{L}\\p{M}\\p{N}]"
    private static let wordOrUnderscore = "[\\p{L}\\p{M}\\p{N}_]"

    /// A bare web address: a scheme (`https://`, `ftp://`, …) or `www.`, up to the next space,
    /// `<`, `>` or backtick. Trailing punctuation is trimmed off by ``bareURLRanges(in:)``.
    private static let bareURL = try! NSRegularExpression(
        pattern: "(?<![\\p{L}\\p{N}])(?:[A-Za-z][A-Za-z0-9+.-]*://|[Ww][Ww][Ww]\\.)[^\\s<>`]+")

    /// The bare URLs in `text`, as UTF-16 ranges — GFM's extended-autolink extent: trailing
    /// `? ! . , : * _ ~` and an unbalanced `)` are not part of the address, so `_https://x.io_`
    /// is an italic address and `(see https://x.io)` keeps its parenthesis.
    static func bareURLRanges(in text: String) -> [NSRange] {
        let ns = text as NSString
        guard ns.range(of: "://").location != NSNotFound || ns.range(of: "www.", options: .caseInsensitive).location != NSNotFound
        else { return [] }
        return bareURL.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap { m in
            var end = m.range.location + m.range.length
            let start = m.range.location
            while end > start {
                let last = ns.character(at: end - 1)
                if trailingPunctuation.contains(last) {
                    end -= 1
                } else if last == 0x29 /* ) */,
                          count(0x29, in: ns, start, end) > count(0x28 /* ( */, in: ns, start, end) {
                    end -= 1
                } else {
                    break
                }
            }
            return end > start ? NSRange(location: start, length: end - start) : nil
        }
    }

    /// The leftmost match of `regex` in `text` neither of whose delimiters — the match's first and
    /// last UTF-16 unit — lies inside a bare URL. A URL's underscores are part of its address, not
    /// markers: `https://x.io/_a_/b` must keep both.
    static func firstMatchOutsideBareURLs(_ regex: NSRegularExpression, in text: String) -> NSTextCheckingResult? {
        matchesOutsideBareURLs(regex, in: text, firstOnly: true).first
    }

    /// Every match ``firstMatchOutsideBareURLs(_:in:)`` would accept, leftmost first and not
    /// overlapping — Kotlin's `findAll` under the same rule. A rejected match restarts the search
    /// one unit after its start, with transparent bounds so the pattern's look-behind still sees
    /// the text before it.
    static func matchesOutsideBareURLs(_ regex: NSRegularExpression, in text: String,
                                       firstOnly: Bool = false) -> [NSTextCheckingResult] {
        let length = (text as NSString).length
        let urls = bareURLRanges(in: text)
        guard !urls.isEmpty else {
            let whole = NSRange(location: 0, length: length)
            return firstOnly ? regex.firstMatch(in: text, range: whole).map { [$0] } ?? [] : regex.matches(in: text, range: whole)
        }
        var out: [NSTextCheckingResult] = []
        var from = 0
        while from < length,
              let m = regex.firstMatch(in: text, options: .withTransparentBounds,
                                       range: NSRange(location: from, length: length - from)) {
            let open = m.range.location, close = m.range.location + m.range.length - 1
            if urls.contains(where: { NSLocationInRange(open, $0) || NSLocationInRange(close, $0) }) {
                from = open + 1
                continue
            }
            out.append(m)
            if firstOnly { break }
            from = max(m.range.location + m.range.length, open + 1)
        }
        return out
    }

    /// Where the italic run closed by the `_` at UTF-16 offset `closer` opens, under
    /// ``underscoreItalicPattern`` and outside bare URLs; `nil` when that underscore closes no run.
    ///
    /// For a composer's as-you-type shortcut, which sees one underscore at a time: the UIKit
    /// composer's typing trigger asks this instead of taking the nearest `_` before the caret,
    /// so `snake_case and more_` stays as typed (L306).
    package static func underscoreItalicOpener(closingAt closer: Int, in text: String) -> Int? {
        matchesOutsideBareURLs(underscoreItalicRegex, in: text)
            .first { $0.range.location + $0.range.length - 1 == closer }?
            .range.location
    }

    private static let underscoreItalicRegex = try! NSRegularExpression(pattern: underscoreItalicPattern)

    private static let trailingPunctuation: Set<unichar> = Set("?!.,:*_~".utf16)

    private static func count(_ unit: unichar, in ns: NSString, _ start: Int, _ end: Int) -> Int {
        (start..<end).reduce(0) { $0 + (ns.character(at: $1) == unit ? 1 : 0) }
    }

    // MARK: - Kotlin string helpers

    private static func group(_ match: NSTextCheckingResult, _ index: Int, in source: NSString) -> String {
        let range = match.range(at: index)
        return range.location == NSNotFound ? "" : source.substring(with: range)
    }

    /// Kotlin's `isBlank()`.
    private static func isBlank(_ s: String) -> Bool {
        s.unicodeScalars.allSatisfy { CharacterSet.whitespacesAndNewlines.contains($0) }
    }

    /// Kotlin's `trimEnd('\n')`. On scalars, not `Character`s: Swift reads `"\r\n"` as one
    /// character, and Kotlin removes only the `\n` of it.
    private static func trimEnd(_ s: String) -> String {
        var scalars = Array(s.unicodeScalars)
        while scalars.last == "\n" { scalars.removeLast() }
        return String(String.UnicodeScalarView(scalars))
    }

    /// Kotlin's `trimStart('\n')`, on scalars for the same reason.
    private static func trimStart(_ s: String) -> String {
        String(String.UnicodeScalarView(s.unicodeScalars.drop { $0 == "\n" }))
    }
}
