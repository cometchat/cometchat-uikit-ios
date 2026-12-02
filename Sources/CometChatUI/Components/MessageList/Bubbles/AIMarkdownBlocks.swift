import SwiftUI
import CometChatCore

// The AI assistant bubble's markdown (bubbles.md §4.15). Android's assistant bubble parses CommonMark
// through Markwon, not the Kit's `MarkdownRenderer`, so on top of the text bubble's blocks it draws
// three things the text bubble does not — **headings**, **GFM tables** and a **copy button on a fenced
// code block** (compose `aiassistantbubble/CometChatAIAssistantBubble.kt:599-710`, kotlin `:154-256` at
// ff3d94b42). Core's `AIMarkdown` splits them out; this file draws them, in v5's look
// (`Components/AI/MarkdownParserBubble.swift` at origin/master-v5):
//
//   blocks 10 apart, uniformly (v5 `:72`)
//   ├─ paragraph / list / quote   the text bubble's own block views, reused unchanged
//   ├─ heading      level 1 Heading4 bold, 2 Body bold, 3…6 Body medium (v5 `MarkdownHeader.swift:41-49`)
//   ├─ code block   corner 12 (v5 `:265`), 22 / 10 insets (`:272`), the copy button 22 × 22 at
//   │               6 / 8 (`:294-297`), horizontally scrollable as Android's is
//   │               (`cometchat_ai_assistant_code_block_layout.xml:18-38`)
//   └─ table        corner 6, 1 pt `strokeDefault` frame (v5 `:391-394`); cells 0.5 pt `strokeDark`,
//                   padding 8, equal widths (`:399-448`); header `background4` / Body bold /
//                   `neutral900`, body `background1` / Caption1 medium / `textPrimary` (`:411-431`)
//
// **Where v5 and Android disagree, v5 decides the look and Android the behaviour** (bubbles.md §2):
// taken from Android — the fenced block's horizontal scroll, its copy having no feedback (Compose
// only calls `setPrimaryClip`, `:741-746`, where v5 pulses the button and fires a haptic, `:338-350`),
// the cell alignment read from the delimiter row (`TableEntry.textGravity`, where v5 centres every
// cell, `:417`), and six heading levels (v5 registers three, `:17-19`). Taken from v5 — every colour,
// font, radius and inset, so Android's 1 pt code-block stroke, circular `neutral800` copy chip,
// `roboto_mono` label sizes and `background4`/`background2` row fills are not drawn. No language
// label: Markwon's code block shows none, unlike the text bubble's (`MarkdownSegments.kt:126-130`).
// Syntax highlighting is **v5's, not Android's** — the one deliberate deviation here: Android installs
// the plugin with a `GrammarLocator` that knows no language and highlights nothing, where v5 colours a
// hard-coded Swift keyword list, `"…"` strings and `//` comments in every fenced block whatever its
// language (`MarkdownParserBubble.swift:302-322`). Copying Android would drop a feature v5 customers
// have, so the copy is overruled (android-bugs.md §3 L261, Ashfaq's decision 2026-10-01). It stays
// language-blind, exactly as v5 is. See `AIMarkdownSyntaxHighlighter`.
// Strings: none of its own (B9) — the copy button takes Core's `a11yCopy`, as v5 does (`:281`).

/// v5's measurements for the assistant bubble's markdown (`MarkdownParserBubble.swift`).
enum AIMarkdownMetrics {
    /// The block stack's spacing — v5 spaces every row by 10, containers included (`:72`). Android
    /// instead gives the code block and the table 10 dp margins of their own.
    static let blockSpacing: CGFloat = 10
    /// The code block: corner 12 (`:265`), the code inset 22 above and below, 10 at the sides (`:272`).
    static let codeCorner: CGFloat = 12                                   // r3
    static let codeInsets = EdgeInsets(top: 22, leading: 10, bottom: 22, trailing: 10)
    /// Its copy button: 22 × 22, 6 from the top and 8 from the trailing edge (`:294-297`).
    static let copySide: CGFloat = 22
    static let copyTop: CGFloat = 6
    static let copyTrailing: CGFloat = 8
    /// The table: corner 6 and a 1 pt frame (`:391-394`), cell borders 0.5 pt (`:407-408`), cell
    /// padding 8 (`:440`).
    static let tableCorner: CGFloat = 6
    static let tableBorder: CGFloat = 1
    static let tableCellBorder: CGFloat = 0.5
    static let tableCellPadding: CGFloat = 8              // p2
}

/// An assistant reply's markdown. The blocks the text bubble already draws are handed straight to it;
/// headings, tables and fenced code blocks are drawn here.
struct AIMarkdownBlocks: View {
    let blocks: [AIMarkdown.Block]
    let style: ResolvedAIAssistantBubbleStyle
    let taps: TextBubbleTaps

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: AIMarkdownMetrics.blockSpacing) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .text(let shared):
                    // The text bubble's own view for the kind — reused, never redrawn (bubbles.md §2).
                    TextBubbleBlocks(blocks: [shared], style: style.markdown, taps: taps)
                case .heading(let level, let text):
                    AIMarkdownHeading(level: level, text: text, style: style, taps: taps)
                case .codeBlock(let code, let language):
                    AIMarkdownCodeBlock(code: code, language: language, style: style)
                case .table(let table):
                    AIMarkdownTable(table: table, style: style, taps: taps)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Heading

/// A heading. Android scales the body size by Markwon's `HEADING_SIZES` and fake-bolds it; v5 gives
/// the three levels it knows three fonts (`MarkdownHeader.swift:41-49`), and v5 decides the look, so
/// levels 4…6 draw as level 3 does.
struct AIMarkdownHeading: View {
    let level: Int
    let text: AttributedString
    let style: ResolvedAIAssistantBubbleStyle
    let taps: TextBubbleTaps

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    /// v5's header fonts: 1 Heading4 bold, 2 Body bold, 3 and deeper Body medium (`:42-49`).
    static func font(_ level: Int, _ typography: CometChatTypography) -> Font {
        switch level {
        case 1: typography.heading4Bold
        case 2: typography.bodyBold
        default: typography.bodyMedium
        }
    }

    var body: some View {
        Text(TextBubbleRuns.swiftUI(text, style.markdown, taps: taps, theme: theme, colorScheme: colorScheme))
            .font(Self.font(level, theme.typography))
            .foregroundStyle(style.markdown.textColor)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("cometchat.message.ai.heading")
    }
}

// MARK: - Code block

/// A fenced code block with a copy button. The code scrolls sideways rather than wrapping, as
/// Android's `HorizontalScrollView` does (`cometchat_ai_assistant_code_block_layout.xml:18-38`), and
/// carries **v5's syntax colour** — Android highlights nothing, and that copy is overruled
/// (android-bugs.md §3 L261, Ashfaq's decision 2026-10-01). Core marks the three token classes
/// (``AIMarkdownSyntaxHighlighter``) and this maps each to v5's colour.
struct AIMarkdownCodeBlock: View {
    let code: String
    let language: String
    let style: ResolvedAIAssistantBubbleStyle

    @Environment(\.colorScheme) private var colorScheme

    /// v5's three token colours — `UIColor.systemBlue` / `.systemOrange` / `.systemGreen`
    /// (`MarkdownParserBubble.swift:315-319`), resolved as the palette's constants
    /// (appearance spec §1.3) because no v6 token matches.
    static func color(_ token: AIMarkdownSyntaxHighlighter.Token, _ colorScheme: ColorScheme) -> Color {
        let constant: CometChatPalette.Constant = switch token {
        case .keyword: .bubbleCodeSyntaxKeyword
        case .string: .bubbleCodeSyntaxString
        case .comment: .bubbleCodeSyntaxComment
        }
        return CometChatColorScheme.color(
            CometChatPalette.color(constant, colorScheme == .dark ? .dark : .light))
    }

    /// The code with Core's marks turned into v5's colours; an unmarked run keeps the code colour.
    /// Every run carries its colour as an attribute — v5 likewise sets `.foregroundColor` over the
    /// whole string and then paints the three classes over it (`MarkdownParserBubble.swift:307-319`),
    /// and a `Text` modifier would otherwise flatten the runs.
    static func highlighted(_ code: String, language: String, _ style: ResolvedAIAssistantBubbleStyle,
                            _ colorScheme: ColorScheme) -> AttributedString {
        var out = AIMarkdownSyntaxHighlighter.highlighted(code, language: language)
        let marked = out.runs.compactMap { run in
            run[CometChatCodeTokenAttribute.self].map { (range: run.range, token: $0) }
        }
        out.foregroundColor = style.markdown.codeTextColor
        for (range, token) in marked { out[range].foregroundColor = Self.color(token, colorScheme) }
        return out
    }

    var body: some View {
        ScrollView(.horizontal) {
            Text(Self.highlighted(code, language: language, style, colorScheme))
                .font(style.markdown.codeFont)
                .textSelection(.disabled)
                .padding(AIMarkdownMetrics.codeInsets)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.markdown.codeBackground,
                    in: RoundedRectangle(cornerRadius: AIMarkdownMetrics.codeCorner))
        .overlay(alignment: .topTrailing) {
            AIMarkdownCopyButton(code: code)
                .padding(.top, AIMarkdownMetrics.copyTop)
                .padding(.trailing, AIMarkdownMetrics.copyTrailing)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cometchat.message.ai.code")
    }
}

/// The code's copy button — v5's 22 × 22 `copyButton` art in `iconTintSecondary`
/// (`MarkdownParserBubble.swift:280-297`). The tap copies the code and shows nothing: Compose only
/// calls `setPrimaryClip` (`CometChatAIAssistantBubble.kt:741-746`), where v5 pulses the button and
/// fires a success haptic (`:338-350`).
struct AIMarkdownCopyButton: View {
    let code: String
    var copy: @MainActor (String) -> Void = { AIMarkdownCopyButton.toPasteboard($0) }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    /// Compose's `ClipData.newPlainText("Code", node.literal)` (`:744-745`).
    static func toPasteboard(_ code: String, _ pasteboard: UIPasteboard = .general) { pasteboard.string = code }

    var body: some View {
        Button { copy(code) } label: {
            Image(CometChatAsset.copy)
                .resizable()
                .scaledToFit()
                .frame(width: AIMarkdownMetrics.copySide, height: AIMarkdownMetrics.copySide)
                .foregroundStyle(theme.colors(for: colorScheme).iconTintSecondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(CometChatStrings.a11yCopy)
        .accessibilityIdentifier("cometchat.message.ai.code.copy")
    }
}

// MARK: - Table

/// A GFM table: v5's bordered card of equal-width cells (`MarkdownParserBubble.swift:362-455`), each
/// cell aligned as its column's delimiter asks — Android's `TableEntry.textGravity`, where v5 centres
/// every cell.
struct AIMarkdownTable: View {
    let table: AIMarkdown.Table
    let style: ResolvedAIAssistantBubbleStyle
    let taps: TextBubbleTaps

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let c = theme.colors(for: colorScheme)
        VStack(spacing: 0) {
            ForEach(Array(table.rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(row.cells.enumerated()), id: \.offset) { _, cell in
                        self.cell(cell, isHeader: row.isHeader, c)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        // v5 fills the card with `backgroundColor01` behind the rows (`:380`).
        .background(c.background1)
        .clipShape(RoundedRectangle(cornerRadius: AIMarkdownMetrics.tableCorner))
        .overlay {
            RoundedRectangle(cornerRadius: AIMarkdownMetrics.tableCorner)
                .strokeBorder(c.strokeDefault, lineWidth: AIMarkdownMetrics.tableBorder)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cometchat.message.ai.table")
    }

    /// One cell: header `background4` / Body bold / `neutral900`, body `background1` / Caption1
    /// medium / `textPrimary` (v5 `:411-431`), padding 8, a 0.5 pt `strokeDark` edge (`:407-408`).
    private func cell(_ cell: AIMarkdown.Table.Cell, isHeader: Bool, _ c: CometChatColorScheme) -> some View {
        Text(TextBubbleRuns.swiftUI(cell.text, style.markdown, taps: taps, theme: theme, colorScheme: colorScheme))
            .font(isHeader ? theme.typography.bodyBold : theme.typography.caption1Medium)
            .foregroundStyle(isHeader ? c.neutral900 : c.textPrimary)
            .multilineTextAlignment(Self.textAlignment(cell.alignment))
            .padding(AIMarkdownMetrics.tableCellPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Self.alignment(cell.alignment))
            .background(isHeader ? c.background4 : c.background1)
            .overlay {
                Rectangle().strokeBorder(c.strokeDark, lineWidth: AIMarkdownMetrics.tableCellBorder)
            }
    }

    static func alignment(_ a: AIMarkdown.Table.Alignment) -> Alignment {
        switch a {
        case .left: .leading
        case .center: .center
        case .right: .trailing
        }
    }

    static func textAlignment(_ a: AIMarkdown.Table.Alignment) -> TextAlignment {
        switch a {
        case .left: .leading
        case .center: .center
        case .right: .trailing
        }
    }
}

// MARK: - Previews

#Preview("AI markdown — headings, a table, a code block") {
    let markdown = """
        # Release 6.0
        ## What changed
        | Platform | Status | Notes |
        |:---|:---:|---:|
        | iOS | **done** | shipped |
        | Android | pending | `next week` |

        ```swift
        let list = CometChatMessageList(state: .populated(rows, hasOlder: false, hasNewer: false))
        ```
        """
    ScrollView {
        CometChatAIAssistantBubble(message: ChatMessage(
            id: 1, kind: .aiAssistant, conversationID: "c", sender: ChatMessage.sampleAlice,
            sentAt: ChatMessage.sampleNow, text: markdown, assistant: AIAssistantReply()))
            .padding()
    }
}
