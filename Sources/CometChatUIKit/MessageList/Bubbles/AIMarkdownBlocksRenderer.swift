import UIKit
import CometChatCore

// The AI assistant bubble's markdown for the View toolkit (bubbles.md §4.15) — the UIKit twin of
// `CometChatUI`'s `AIMarkdownBlocks`, and the same Android source: the Kotlin assistant bubble builds
// a CommonMark **Markwon** instance rather than running the Kit's `MarkdownRenderer`
// (`aiassistantbubble/CometChatAIAssistantBubble.kt:150-185` at ff3d94b42) and a `MarkwonAdapter` that
// gives `FencedCodeBlock` a copy button and `TableBlock` a table layout (`:190-256`), so the assistant
// bubble — and only it — draws headings, tables and a copyable code block. Core's `AIMarkdown` splits
// them out; this renderer draws them, in v5's look (`Components/AI/MarkdownParserBubble.swift` at
// origin/master-v5), measured exactly as the SwiftUI side measures it (`AIMarkdownMetrics`).
//
// Paragraphs, list items and quotes go straight to `TextBlocksRenderer` — the text bubble's own views,
// reused. Where v5 and Android disagree the split is the SwiftUI side's: v5 decides every colour, font,
// radius and inset; Android decides the fenced block's sideways scroll, its copy having no feedback,
// the cell alignment read from the delimiter row, and six heading levels. No language label (Markwon
// shows none).
//
// Syntax colour is **v5's, not Android's** — the one deliberate deviation here. Android installs
// Markwon's `SyntaxHighlightPlugin` with a `GrammarLocator` that knows no language and so highlights
// nothing, where v5 colours a hard-coded Swift keyword list, `"…"` strings and `//` comments in every
// fenced block whatever its language (`MarkdownParserBubble.swift:302-322`); copying Android would
// drop a feature v5 customers have, so the copy is overruled (android-bugs.md §3 L261, Ashfaq's
// decision 2026-10-01). Core marks the token classes (`AIMarkdownSyntaxHighlighter`), this paints them.

/// v5's measurements (`MarkdownParserBubble.swift`); the SwiftUI toolkit's `AIMarkdownMetrics`.
enum AIMarkdownMetrics {
    /// v5 spaces every markdown row by 10, containers included (`:72`).
    static let blockSpacing: CGFloat = 10
    static let codeCorner: CGFloat = 12                                             // r3
    static let codeInsets = UIEdgeInsets(top: 22, left: 10, bottom: 22, right: 10)   // `:272`
    static let copySide: CGFloat = 22                                               // `:296-297`
    static let copyTop: CGFloat = 6                                                 // `:294`
    static let copyTrailing: CGFloat = 8                                            // `:295`
    static let tableCorner: CGFloat = 6                                             // `:393`
    static let tableBorder: CGFloat = 1                                             // `:392`
    static let tableCellBorder: CGFloat = 0.5                                       // `:408`
    static let tableCellPadding: CGFloat = 8                                        // `:440`, p2
}

/// Core's `AIMarkdown` blocks as UIKit views.
@MainActor
enum AIMarkdownBlocksRenderer {

    /// Fills `stack` with one view per block, 10 apart.
    static func render(_ blocks: [AIMarkdown.Block], into stack: UIStackView, style s: ResolvedBubbleStyle,
                       theme t: CometChatUIKitTheme, maxWidth: CGFloat) {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        stack.axis = .vertical
        stack.alignment = .leading
        stack.spacing = AIMarkdownMetrics.blockSpacing
        let palette = TextPalette(style: s, alignment: .left, theme: t)
        for block in blocks {
            let view: UIView
            var fillsWidth = false
            switch block {
            case .text(let shared):
                // The text bubble's own views for the kind — reused, never redrawn.
                let column = UIStackView()
                column.axis = .vertical
                column.alignment = .leading
                TextBlocksRenderer.render([shared], into: column, style: s, alignment: .left,
                                          theme: t, maxWidth: maxWidth)
                view = column
            case .heading(let level, let text):
                view = heading(level, text, palette, theme: t, maxWidth: maxWidth)
            case .codeBlock(let code, let language):
                view = AIMarkdownCodeBlockView(code: code, language: language, palette: palette, theme: t)
                fillsWidth = true
            case .table(let table):
                view = AIMarkdownTableView(table: table, palette: palette, theme: t)
                fillsWidth = true
            }
            stack.addArrangedSubview(view)
            // The code card and the table are `match_parent` on Android and pinned to the stack in v5;
            // a paragraph still hugs its text, as the text bubble's blocks do.
            if fillsWidth { view.widthAnchor.constraint(equalToConstant: maxWidth).isActive = true }
        }
    }

    /// A heading in v5's header font: 1 Heading4 bold, 2 Body bold, 3 and deeper Body medium
    /// (`MarkdownHeader.swift:42-49`); Android instead scales the body size by Markwon's
    /// `HEADING_SIZES`, and v5 decides the look.
    static func font(_ level: Int, _ t: CometChatUIKitTheme) -> UIFont {
        switch level {
        case 1: t.heading4Bold
        case 2: t.bodyBold
        default: t.bodyMedium
        }
    }

    private static func heading(_ level: Int, _ text: AttributedString, _ p: TextPalette,
                               theme t: CometChatUIKitTheme, maxWidth: CGFloat) -> UIView {
        let label = MessageLinkLabel()
        let attributed = NSMutableAttributedString(attributedString: p.attributed(text))
        attributed.addAttribute(.font, value: font(level, t),
                                range: NSRange(location: 0, length: attributed.length))
        label.attributedText = attributed
        label.preferredMaxLayoutWidth = maxWidth
        label.accessibilityTraits.insert(.header)
        label.accessibilityIdentifier = "cometchat.message.ai.heading"
        return label
    }
}

// MARK: - Code block

/// A fenced code block and its copy button: corner 12, the code inset 22 / 10 and scrolling sideways
/// as Android's `HorizontalScrollView` does
/// (`cometchat_ai_assistant_code_block_layout.xml:18-38`; v5 `MarkdownParserBubble.swift:263-299`).
@MainActor
final class AIMarkdownCodeBlockView: UIView {
    private let scroll = UIScrollView()
    private let label = UILabel()
    private let copyButton = UIButton(type: .system)
    private let code: String

    /// Where a tapped copy goes — the general pasteboard, as the Kotlin bubble's `copyCode` does. A
    /// test replaces it rather than writing to the device's pasteboard.
    var onCopy: (String) -> Void = { UIPasteboard.general.string = $0 }

    init(code: String, language: String, palette: TextPalette, theme t: CometChatUIKitTheme) {
        self.code = code
        super.init(frame: .zero)
        backgroundColor = palette.codeBackground
        layer.cornerRadius = AIMarkdownMetrics.codeCorner
        layer.masksToBounds = true

        // v5's syntax colour, not Android's (L261, the deviation): Core marks the three token classes
        // and each is painted in v5's colour over the plain code colour.
        label.attributedText = Self.highlighted(code, language: language, palette, theme: t)
        label.numberOfLines = 0
        scroll.showsVerticalScrollIndicator = false
        // A code line does not wrap — it scrolls, as Android's `HorizontalScrollView` scrolls it. The
        // content guide carries the width, the frame guide takes its height from the label.
        let insets = AIMarkdownMetrics.codeInsets
        label.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: insets.left),
            label.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -insets.right),
            label.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: insets.top),
            label.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -insets.bottom),
            scroll.heightAnchor.constraint(equalTo: label.heightAnchor, constant: insets.top + insets.bottom),
        ])
        cometChatEmbed(scroll)

        copyButton.setImage(CometChatAsset.copy.uiImage.withRenderingMode(.alwaysTemplate), for: .normal)
        copyButton.tintColor = t.iconTintSecondary
        copyButton.addTarget(self, action: #selector(copyTapped), for: .touchUpInside)
        copyButton.accessibilityLabel = CometChatStrings.a11yCopy
        copyButton.accessibilityIdentifier = "cometchat.message.ai.code.copy"
        copyButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(copyButton)
        NSLayoutConstraint.activate([
            copyButton.topAnchor.constraint(equalTo: topAnchor, constant: AIMarkdownMetrics.copyTop),
            copyButton.trailingAnchor.constraint(equalTo: trailingAnchor,
                                                 constant: -AIMarkdownMetrics.copyTrailing),
            copyButton.widthAnchor.constraint(equalToConstant: AIMarkdownMetrics.copySide),
            copyButton.heightAnchor.constraint(equalToConstant: AIMarkdownMetrics.copySide),
        ])
        accessibilityIdentifier = "cometchat.message.ai.code"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// v5's three token colours — `UIColor.systemBlue` / `.systemOrange` / `.systemGreen`
    /// (`MarkdownParserBubble.swift:315-319`), taken from the palette's constants (appearance spec
    /// §1.3) because no v6 token matches; the SwiftUI toolkit reads the same three.
    static func color(_ token: AIMarkdownSyntaxHighlighter.Token, _ t: CometChatUIKitTheme) -> UIColor {
        switch token {
        case .keyword: t.composerConstant(.bubbleCodeSyntaxKeyword)
        case .string: t.composerConstant(.bubbleCodeSyntaxString)
        case .comment: t.composerConstant(.bubbleCodeSyntaxComment)
        }
    }

    /// The code in v5's monospaced code colour, with Core's token marks painted over it. An unmarked
    /// run keeps the code colour, and a block with no token draws exactly as it did before.
    static func highlighted(_ code: String, language: String, _ p: TextPalette,
                            theme t: CometChatUIKitTheme) -> NSAttributedString {
        let marked = AIMarkdownSyntaxHighlighter.highlighted(code, language: language)
        let out = NSMutableAttributedString(
            string: String(marked.characters),
            attributes: [.font: UIFont.cometChatMonospaced(13), .foregroundColor: p.textColor])
        var offset = 0
        for run in marked.runs {
            let length = String(marked[run.range].characters).utf16.count
            defer { offset += length }
            guard let token = run[CometChatCodeTokenAttribute.self], length > 0 else { continue }
            out.addAttribute(.foregroundColor, value: Self.color(token, t),
                             range: NSRange(location: offset, length: length))
        }
        return out
    }

    /// The Kotlin bubble's `copyCode`: `ClipData.newPlainText` and nothing else — no feedback, where
    /// v5 pulses the button and fires a haptic (`CometChatAIAssistantBubble.kt:849-856`; v5 `:333-350`).
    /// What the copy button does: the code onto the pasteboard, and nothing else.
    func copyCode() { onCopy(code) }

    @objc private func copyTapped() { copyCode() }
}

// MARK: - Table

/// A GFM table: v5's bordered card of equal-width cells (`MarkdownParserBubble.swift:362-455`), each
/// cell aligned as its column's delimiter row asks (Android's `TableEntry.textGravity`, where v5
/// centres every cell).
@MainActor
final class AIMarkdownTableView: UIView {

    init(table: AIMarkdown.Table, palette: TextPalette, theme t: CometChatUIKitTheme) {
        super.init(frame: .zero)
        backgroundColor = t.background1                        // v5 `:380`
        layer.borderColor = t.strokeDefault.cgColor            // `:391-392`
        layer.borderWidth = AIMarkdownMetrics.tableBorder
        layer.cornerRadius = AIMarkdownMetrics.tableCorner
        clipsToBounds = true

        let column = UIStackView()
        column.axis = .vertical
        column.spacing = 0
        column.alignment = .fill
        for row in table.rows {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.distribution = .fillEqually             // v5 `:402`
            rowStack.spacing = 0
            rowStack.alignment = .fill
            for cell in row.cells {
                rowStack.addArrangedSubview(self.cell(cell, isHeader: row.isHeader, palette, t))
            }
            column.addArrangedSubview(rowStack)
        }
        cometChatEmbed(column)
        accessibilityIdentifier = "cometchat.message.ai.table"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Header `background4` / Body bold / `neutral900`, body `background1` / Caption1 medium /
    /// `textPrimary` (v5 `:411-431`), padding 8, a 0.5 pt `strokeDark` edge (`:407-408`).
    private func cell(_ cell: AIMarkdown.Table.Cell, isHeader: Bool, _ p: TextPalette,
                      _ t: CometChatUIKitTheme) -> UIView {
        let container = UIView()
        container.backgroundColor = isHeader ? t.background4 : t.background1
        container.layer.borderColor = t.strokeDark.cgColor
        container.layer.borderWidth = AIMarkdownMetrics.tableCellBorder
        let label = MessageLinkLabel()
        let attributed = NSMutableAttributedString(attributedString: p.attributed(cell.text))
        attributed.addAttributes([.font: isHeader ? t.bodyBold : t.caption1Medium,
                                  .foregroundColor: isHeader ? t.neutral900 : t.textPrimary],
                                 range: NSRange(location: 0, length: attributed.length))
        label.attributedText = attributed
        label.numberOfLines = 0
        label.textAlignment = Self.textAlignment(cell.alignment)
        container.cometChatEmbed(label, insets: UIEdgeInsets(
            top: AIMarkdownMetrics.tableCellPadding, left: AIMarkdownMetrics.tableCellPadding,
            bottom: AIMarkdownMetrics.tableCellPadding, right: AIMarkdownMetrics.tableCellPadding))
        return container
    }

    /// Android's `TableEntry.textGravity`: `LEFT` / `CENTER_HORIZONTAL` / `RIGHT`, a plain `---`
    /// column being `Table.Alignment.LEFT`.
    static func textAlignment(_ a: AIMarkdown.Table.Alignment) -> NSTextAlignment {
        switch a {
        case .left: .natural
        case .center: .center
        case .right: .right
        }
    }
}
