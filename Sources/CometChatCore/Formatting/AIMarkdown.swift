import Foundation

/// The AI assistant bubble's markdown blocks — the block set **Markwon** gives Android's assistant
/// bubble, which the Kit's own `MarkdownRenderer` does not have.
///
/// Android draws two different markdowns. The text bubble (and every caption) runs
/// `chatuikit-core/.../core/formatter/MarkdownRenderer.kt` — paragraphs, fenced code, bullet and
/// ordered items, blockquotes, and nothing else (`:16-47`); that is ``BubbleMarkdown``. The
/// assistant bubble instead builds a CommonMark **Markwon** instance
/// (compose `aiassistantbubble/CometChatAIAssistantBubble.kt:599-629`, kotlin `:154-184`) with
/// `TableEntryPlugin` and a `MarkwonAdapter` that gives `FencedCodeBlock` a copy button and
/// `TableBlock` a table layout (compose `:631-710`, kotlin `:190-256`) — so **only the assistant
/// bubble draws headings, tables and a code-block copy button**.
///
/// This type adds exactly those three over ``BubbleMarkdown``: ATX and setext **headings**
/// (Markwon core's `Heading`), GFM **tables** (`TableBlock`), and CommonMark **fenced code blocks**
/// carrying their language so the bubble can hang a copy button off them. Everything else — the
/// paragraphs, lists, quotes and all inline marking — is handed to ``BubbleMarkdown`` unchanged, so
/// the two bubbles agree wherever Android's two parsers agree.
///
/// Syntax highlighting is ``AIMarkdownSyntaxHighlighter``: v5's hard-coded Swift token set, applied
/// to every fenced block whatever its language — a **deliberate deviation** from Android, which
/// highlights nothing (see that type, and android-bugs.md L261).
public enum AIMarkdown {

    /// One block of an assistant reply.
    public enum Block: Equatable, Sendable {
        /// A paragraph, list item or quote — ``BubbleMarkdown``'s block, drawn as the text bubble
        /// draws it. Android renders these through Markwon's default `Node` entry
        /// (compose `:632-660`), which is the same block set.
        case text(BubbleMarkdown.Block)
        /// An ATX or setext heading, `level` 1…6 — Markwon core's `Heading`, whose theme scales the
        /// body size by `MarkwonTheme.HEADING_SIZES` `{2, 1.5, 1.17, 1, .83, .67}` and fake-bolds it
        /// (markwon-core 4.6.2 `MarkwonTheme.applyHeadingTextStyle`). The *look* here is v5's three
        /// header fonts (`MarkdownHeader.swift:41-49`) — see the bubble.
        case heading(level: Int, text: AttributedString)
        /// A fenced code block and its info-string language, drawn with a copy button
        /// (compose `:663-701`, kotlin `:220-248`).
        case codeBlock(code: String, language: String)
        /// A GFM table (`TableBlock`, compose `:702-709`, kotlin `:249-256`).
        case table(Table)
    }

    /// A GFM table as `TableEntry` binds it: a header row then the body rows, every row the header's
    /// width, each cell carrying its column's alignment
    /// (markwon recycler-table 4.6.2 `TableEntry.bindHolder`, `textGravity`).
    public struct Table: Equatable, Sendable {
        /// The column's alignment from the delimiter row. A plain `---` is
        /// `io.noties.markwon.ext.tables.Table.Alignment.LEFT`.
        public enum Alignment: Sendable { case left, center, right }

        public struct Cell: Equatable, Sendable {
            public let text: AttributedString
            public let alignment: Alignment
            public init(text: AttributedString, alignment: Alignment) {
                self.text = text
                self.alignment = alignment
            }
        }

        public struct Row: Equatable, Sendable {
            /// The header row's cells are fake-bolded and its background is the header colour
            /// (`TableEntry.bindHolder`).
            public let isHeader: Bool
            public let cells: [Cell]
            public init(isHeader: Bool, cells: [Cell]) {
                self.isHeader = isHeader
                self.cells = cells
            }
        }

        public let rows: [Row]
        public init(rows: [Row]) { self.rows = rows }

        /// Every row has the header's width, so this is the column count.
        public var columnCount: Int { rows.first?.cells.count ?? 0 }
    }

    // MARK: - Parsing

    /// The reply's blocks. Headings, tables and fenced code blocks are lifted out line by line; every
    /// other run of lines goes to ``BubbleMarkdown/blocks(_:)``, so a paragraph, list or quote in an
    /// assistant reply is parsed and marked exactly as one in a text bubble.
    public static func blocks(_ markdown: String) -> [Block] {
        var out: [Block] = []
        var pending: [String] = []

        /// The accumulated paragraph lines as ``BubbleMarkdown`` blocks.
        func flush() {
            guard !pending.isEmpty else { return }
            let text = pending.joined(separator: "\n")
            pending.removeAll()
            guard !text.isEmpty else { return }
            out += BubbleMarkdown.blocks(AttributedString(text)).map { .text($0) }
        }

        let lines = markdown.components(separatedBy: "\n")
        var i = 0
        while i < lines.count {
            let line = lines[i]

            if let fence = openingFence(line) {
                flush()
                var body: [String] = []
                var j = i + 1
                while j < lines.count, !isClosingFence(lines[j], fence) {
                    body.append(stripIndent(lines[j], fence.indent))
                    j += 1
                }
                // An unclosed fence runs to the end of the text, as CommonMark closes it there.
                i = j < lines.count ? j + 1 : j
                out.append(.codeBlock(code: body.joined(separator: "\n"), language: fence.language))
                continue
            }

            if let heading = atxHeading(line) {
                flush()
                out.append(.heading(level: heading.level, text: inline(heading.text)))
                i += 1
                continue
            }

            if let level = setextUnderline(line), let run = trailingParagraphRun(pending) {
                pending.removeLast(run.count)
                flush()
                out.append(.heading(level: level, text: inline(run.joined(separator: "\n"))))
                i += 1
                continue
            }

            if let table = table(lines, at: i) {
                flush()
                out.append(.table(table.table))
                i = table.next
                continue
            }

            pending.append(line)
            i += 1
        }
        flush()
        return out
    }

    /// A heading's or cell's text with its inline markers stripped and marked — the Kit's inline
    /// pass (``BubbleMarkdown/segmentText(_:formatted:)`` with no formatter output), so bold, italic,
    /// inline code and links inside a heading or a table cell behave as they do in a paragraph.
    private static func inline(_ text: String) -> AttributedString {
        BubbleMarkdown.segmentText(text, formatted: nil)
    }

    // MARK: Fenced code blocks

    private struct Fence {
        let marker: Character
        let length: Int
        let indent: Int
        let language: String
    }

    /// CommonMark's opening code fence: three or more backticks or tildes, indented at most three
    /// spaces. The language is the first word of the info string; a backtick-fenced info string may
    /// not contain a backtick.
    private static func openingFence(_ line: String) -> Fence? {
        let indent = leadingSpaces(line)
        guard indent <= 3 else { return nil }
        var rest = Array(line.dropFirst(indent))
        guard let marker = rest.first, marker == "`" || marker == "~" else { return nil }
        var length = 0
        while length < rest.count, rest[length] == marker { length += 1 }
        guard length >= 3 else { return nil }
        rest.removeFirst(length)
        let info = String(rest).trimmingCharacters(in: .whitespaces)
        if marker == "`", info.contains("`") { return nil }
        let language = info.split(whereSeparator: { $0 == " " || $0 == "\t" }).first.map(String.init) ?? ""
        return Fence(marker: marker, length: length, indent: indent, language: language)
    }

    /// CommonMark's closing fence: the same character, at least as long, nothing but spaces after it.
    private static func isClosingFence(_ line: String, _ fence: Fence) -> Bool {
        let indent = leadingSpaces(line)
        guard indent <= 3 else { return false }
        let rest = Array(line.dropFirst(indent))
        var length = 0
        while length < rest.count, rest[length] == fence.marker { length += 1 }
        guard length >= fence.length else { return false }
        return rest[length...].allSatisfy { $0 == " " || $0 == "\t" }
    }

    /// The fence's own indentation is removed from each content line, no more (CommonMark).
    private static func stripIndent(_ line: String, _ indent: Int) -> String {
        var dropped = 0
        var scalars = Substring(line)
        while dropped < indent, scalars.first == " " {
            scalars = scalars.dropFirst()
            dropped += 1
        }
        return String(scalars)
    }

    // MARK: Headings

    /// CommonMark's ATX heading: one to six `#` indented at most three spaces, then a space or the
    /// end of the line; an optional closing run of `#` is dropped. `#tag` is not a heading.
    private static func atxHeading(_ line: String) -> (level: Int, text: String)? {
        let indent = leadingSpaces(line)
        guard indent <= 3 else { return nil }
        let rest = line.dropFirst(indent)
        var level = 0
        var index = rest.startIndex
        while index < rest.endIndex, rest[index] == "#", level < 7 {
            level += 1
            index = rest.index(after: index)
        }
        guard (1...6).contains(level) else { return nil }
        if index < rest.endIndex, rest[index] != " ", rest[index] != "\t" { return nil }
        var text = String(rest[index...]).trimmingCharacters(in: .whitespaces)
        // A closing sequence is only a closing sequence when whitespace (or nothing) precedes it.
        if text.last == "#" {
            var trimmed = Substring(text)
            while trimmed.last == "#" { trimmed = trimmed.dropLast() }
            if trimmed.isEmpty || trimmed.last == " " || trimmed.last == "\t" {
                text = String(trimmed).trimmingCharacters(in: .whitespaces)
            }
        }
        return (level, text)
    }

    /// CommonMark's setext underline: a run of `=` (level 1) or `-` (level 2) indented at most three
    /// spaces, with only spaces after it.
    private static func setextUnderline(_ line: String) -> Int? {
        let indent = leadingSpaces(line)
        guard indent <= 3 else { return nil }
        let rest = Array(line.dropFirst(indent))
        guard let marker = rest.first, marker == "=" || marker == "-" else { return nil }
        var length = 0
        while length < rest.count, rest[length] == marker { length += 1 }
        guard rest[length...].allSatisfy({ $0 == " " || $0 == "\t" }) else { return nil }
        return marker == "=" ? 1 : 2
    }

    /// The trailing run of plain paragraph lines a setext underline would turn into a heading. `nil`
    /// when the last pending line is blank or starts a list or a quote, which a setext underline
    /// cannot interrupt.
    private static func trailingParagraphRun(_ pending: [String]) -> [String]? {
        var run: [String] = []
        for line in pending.reversed() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, !isListOrQuote(line) else { break }
            run.insert(line, at: 0)
        }
        return run.isEmpty ? nil : run
    }

    /// The line starts one of ``MarkdownRenderer``'s line blocks — `- `, `> ` or `N. `.
    private static func isListOrQuote(_ line: String) -> Bool {
        if line.hasPrefix("- ") || line.hasPrefix("> ") { return true }
        var digits = 0
        var index = line.startIndex
        while index < line.endIndex, line[index].isASCII, line[index].isNumber {
            digits += 1
            index = line.index(after: index)
        }
        return digits > 0 && line[index...].hasPrefix(". ")
    }

    // MARK: Tables

    /// A GFM table starting at `index`: a header row of pipe-separated cells, a delimiter row of the
    /// same width, then body rows until a line that is not a row. Body rows are cut or padded to the
    /// header's width, as `TableEntry` binds the header's column count.
    private static func table(_ lines: [String], at index: Int) -> (table: Table, next: Int)? {
        guard index + 1 < lines.count, lines[index].contains("|") else { return nil }
        let header = cells(lines[index])
        guard !header.isEmpty, let alignments = delimiterRow(lines[index + 1]), alignments.count == header.count
        else { return nil }

        var rows = [Table.Row(isHeader: true, cells: zip(header, alignments).map {
            Table.Cell(text: inline($0), alignment: $1)
        })]
        var i = index + 2
        while i < lines.count, lines[i].contains("|"),
              !lines[i].trimmingCharacters(in: .whitespaces).isEmpty {
            var row = cells(lines[i])
            if row.count > header.count { row.removeLast(row.count - header.count) }
            while row.count < header.count { row.append("") }
            rows.append(Table.Row(isHeader: false, cells: zip(row, alignments).map {
                Table.Cell(text: inline($0), alignment: $1)
            }))
            i += 1
        }
        return (Table(rows: rows), i)
    }

    /// A row's cells: one leading and one trailing pipe dropped, then split on unescaped pipes, each
    /// cell trimmed (GFM).
    private static func cells(_ line: String) -> [String] {
        var body = Substring(line.trimmingCharacters(in: .whitespaces))
        if body.first == "|" { body = body.dropFirst() }
        if body.last == "|", !body.hasSuffix("\\|") { body = body.dropLast() }
        var out: [String] = []
        var current = ""
        var escaped = false
        for character in body {
            if escaped {
                // GFM: `\|` is a literal pipe inside a cell; any other escape stays as written.
                current += character == "|" ? "|" : "\\\(character)"
                escaped = false
                continue
            }
            if character == "\\" { escaped = true; continue }
            if character == "|" { out.append(current.trimmingCharacters(in: .whitespaces)); current = ""; continue }
            current.append(character)
        }
        if escaped { current += "\\" }
        out.append(current.trimmingCharacters(in: .whitespaces))
        return out
    }

    /// The delimiter row's alignments, or `nil` when the line is not one. Each cell is `-`+ with an
    /// optional leading or trailing colon.
    private static func delimiterRow(_ line: String) -> [Table.Alignment]? {
        guard leadingSpaces(line) <= 3, line.contains("|") || line.contains("-") else { return nil }
        let parts = cells(line)
        guard !parts.isEmpty else { return nil }
        var out: [Table.Alignment] = []
        for part in parts {
            var body = Substring(part)
            let left = body.first == ":"
            if left { body = body.dropFirst() }
            let right = body.last == ":"
            if right { body = body.dropLast() }
            guard !body.isEmpty, body.allSatisfy({ $0 == "-" }) else { return nil }
            out.append(left && right ? .center : (right ? .right : .left))
        }
        return out
    }

    // MARK: Helpers

    private static func leadingSpaces(_ line: String) -> Int {
        var count = 0
        for character in line {
            if character == " " { count += 1 } else { break }
        }
        return count
    }
}

/// Which of v5's three code-token classes a run of a fenced code block is. Set on every run
/// ``AIMarkdownSyntaxHighlighter`` marked; unmarked runs carry no attribute.
///
/// Core marks, it does not style (``BubbleMarkdown``): the class is the mark, and each toolkit
/// holds the colour — v5 paints these with `UIColor.systemBlue` / `.systemOrange` / `.systemGreen`
/// (`MarkdownParserBubble.swift:314-319`), which the palette carries as `bubbleCodeSyntaxKeyword`,
/// `bubbleCodeSyntaxString` and `bubbleCodeSyntaxComment`.
public enum CometChatCodeTokenAttribute: AttributedStringKey {
    /// The token class the run is.
    public typealias Value = AIMarkdownSyntaxHighlighter.Token
    /// The attribute's name, `CometChatCodeToken`.
    public static let name = "CometChatCodeToken"
}

/// The assistant bubble's code-block syntax highlighter — **v5's, a deliberate deviation from
/// Android** (android-bugs.md §3 L261, Ashfaq's decision 2026-10-01).
///
/// Both Android toolkits install Markwon's `SyntaxHighlightPlugin` with a `Prism4j` built on their
/// own `GrammarLocator` (compose `aiassistantbubble/CometChatAIAssistantBubble.kt:596`, `:610`;
/// kotlin `:151`, `:165`). That locator returns `null` for **every** language and an **empty**
/// language set (compose/kotlin `aiassistantbubble/GrammarLocator.kt:15-17`), and with no grammar
/// `Prism4jSyntaxHighlight.highlightWithLanguageInfo` hands the code back untouched
/// (markwon syntax-highlight 4.6.2) — Android highlights nothing, whatever the language.
///
/// iOS v5 **does** highlight, in both AI bubbles
/// (`CodeBlockView.applySyntaxHighlighting`, `MarkdownParserBubble.swift:302-322`, called `:258`;
/// built by `CombinedMarkdownBubbleView` `:115`, which `CometChatAIAssistantBubble.swift:58` and
/// `CometChatStreamBubble.swift:23` construct). Copying Android's empty grammar would drop a
/// feature v5 customers have, so v5 wins here and this is ported exactly:
///
///   1. a **hard-coded 18-word Swift keyword list**, whole words only, ``Token/keyword``
///   2. `"…"` **string literals**, shortest match, single line, ``Token/string``
///   3. `//` **line comments** to the end of the line, ``Token/comment``
///
/// applied **in that order**, each overwriting the one before it — so a keyword inside a string is
/// a string, and anything inside a `//` comment is a comment, exactly as v5's three
/// `addAttribute(.foregroundColor…)` passes land (`:314-319`).
///
/// **Language-blind, as v5 is**: v5 parses the fence's info string (`:98`) and stores it (`:248`)
/// but never reads it, so the Swift set is applied to a `kotlin`, `json` or unlabelled block too.
/// That is kept deliberately — the owner chose v5's exact behaviour over an improvement — and
/// pinned by the `"L261 · deviation · …"` tests.
public enum AIMarkdownSyntaxHighlighter {

    /// One of v5's three token classes (`:310-319`).
    public enum Token: Hashable, Sendable {
        /// A Swift keyword — v5's `UIColor.systemBlue` (`:315`).
        case keyword
        /// A `"…"` string literal — `UIColor.systemOrange` (`:317`).
        case string
        /// A `//` line comment — `UIColor.systemGreen` (`:319`).
        case comment
    }

    /// v5's keyword list, in v5's order (`MarkdownParserBubble.swift:310-313`). Swift's, and the
    /// only set there is: no language has its own.
    public static let keywords: [String] = [
        "class", "struct", "enum", "protocol", "extension", "func", "var", "let",
        "if", "else", "for", "while", "switch", "case", "return", "import", "guard",
    ]

    /// Whether `language` is highlighted. Always `true`: v5 applies the Swift set to every fenced
    /// block and never reads the fence's language.
    public static func highlights(_ language: String) -> Bool { true }

    /// `code` with v5's three token classes marked as ``CometChatCodeTokenAttribute`` runs. The
    /// language is accepted and ignored, as v5 ignores it.
    public static func highlighted(_ code: String, language: String) -> AttributedString {
        let text = code as NSString
        guard text.length > 0 else { return AttributedString(code) }
        // v5's three passes, in v5's order — later wins (`:314-319`).
        var marks = [Token?](repeating: nil, count: text.length)
        for (pattern, token) in Self.passes {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            for match in regex.matches(in: code, range: NSRange(location: 0, length: text.length)) {
                let range = match.range
                guard range.location != NSNotFound, range.length > 0 else { continue }
                for i in range.location..<min(range.location + range.length, text.length) { marks[i] = token }
            }
        }

        var out = AttributedString()
        var start = 0
        while start < text.length {
            let token = marks[start]
            var end = start + 1
            while end < text.length, marks[end] == token { end += 1 }
            var run = AttributedString(text.substring(with: NSRange(location: start, length: end - start)))
            if let token { run[CometChatCodeTokenAttribute.self] = token }
            out.append(run)
            start = end
        }
        return out
    }

    /// v5's three regexes, in the order it applies them (`:314-319`). `.` does not match a newline,
    /// so a string literal and a comment both stop at the end of their line, as on v5.
    private static let passes: [(pattern: String, token: Token)] = [
        ("\\b(" + keywords.joined(separator: "|") + ")\\b", .keyword),
        ("\"(.*?)\"", .string),
        ("//.*", .comment),
    ]
}
