import SwiftUI
import CometChatCore
import CometChatCardsSwift

// The AI assistant bubble (bubbles.md §4.15; plan §4 states 35–37). Behaviour is Compose's
// `CometChatAIAssistantBubble` (`aiassistantbubble/CometChatAIAssistantBubble.kt` at ff3d94b42), drawn
// for the `agentic` category (`InternalContentRenderer.kt:378-379`, `:1598-1609`); what it reads is
// Core's `AIAssistantReply` — the final message's elements or the streaming placeholder's blocks, which
// the list store folds in by `runId` (plan §2.3). The look is v5's (`Components/AI/CometChatAIAssistantBubble.swift`,
// `CometChatStreamBubble.swift`, `MarkdownParserBubble.swift` at origin/master-v5):
//
//   final reply    ≤ 65 % of the list's width (v5 `:39`); insets 0 top / bottom, p3 sides (v5 `:62-67`)
//   │              blocks 10 apart (`MarkdownParserBubble.swift:72`)
//   ├─ text        markdown through `AIMarkdown` / `AIMarkdownBlocks` — the text bubble's blocks (B5)
//   │              plus Markwon's headings, tables and copyable code blocks — v5's AI text:
//   │              textPrimary, Body regular, primary links
//   └─ card        centred, ≤ 65 % of the list's width (Compose `:352-360`), 4 above and below (v5 `:430-433`)
//   placeholder    insets 3 top, 8 sides, 10 bottom; blocks 6 apart (v5 `CometChatStreamBubble.swift:128-142`)
//   ├─ thinking    "Thinking..." in Heading4 regular textTertiary, v5's shimmer sweep (`:500-586`)
//   ├─ card, building   a spinner and its label, Caption1 regular textSecondary, 44 high (`:344-375`)
//   └─ error box   errorColor100, corner 12, min height 52, margins 8; Caption1 regular error text
//                  (`:103-126`), after Compose's 16 pt alert glyph, 8 apart (`:479-494`)
//
// Not taken from Compose: its 70 % width, 12 / 8 padding, alpha-pulsing Body label and 8-corner
// `backgroundColor3` error card. Not taken from v5: the cell's own avatar and corner-16 bubble — the
// row draws those (plan §5) — and the thinking label's animated dots, which Compose's text does not have.
// Strings: none of its own (B9) — Core's `CometChatStrings`, the mapper's text, and the stream's labels.

/// The built-in AI assistant factory — `agentic/assistant`, final replies and the streaming placeholder.
public struct AIAssistantBubbleFactory: BubbleFactory {
    public init() {}
    public var kind: MessageKind { .aiAssistant }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        // Always the default incoming style — a list's never reaches the bubble (L13).
        AnyView(CometChatAIAssistantBubble(message: message))
    }
}

/// v5's measurements (v6 has no spacing tokens — bubbles.md §3).
enum AIAssistantBubbleMetrics {
    /// The final reply's width cap: 65 % of the screen (`CometChatAIAssistantBubble.swift:39`) — the
    /// list's width here, v5's 375 pt screen outside a list.
    static func maxWidth(listWidth: CGFloat?) -> CGFloat { (listWidth ?? 375) * 0.65 }
    /// A card's width cap — Compose's 65 % of the screen (`CometChatAIAssistantBubble.kt:287`, `:355`).
    static func cardMaxWidth(listWidth: CGFloat?) -> CGFloat { (listWidth ?? 375) * 0.65 }
    /// The final reply's insets: 0 top and bottom, `p3` at the sides (`CometChatAIAssistantBubble.swift:62-67`).
    static let staticInsets = EdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12)
    /// The markdown stack's spacing (`MarkdownParserBubble.swift:72`).
    static let staticSpacing: CGFloat = 10
    /// The placeholder's stack insets: 3 top, 8 sides, 10 bottom (`CometChatStreamBubble.swift:137-142`).
    static let streamInsets = EdgeInsets(top: 3, leading: 8, bottom: 10, trailing: 8)
    /// The placeholder's stack spacing (`:130`).
    static let streamSpacing: CGFloat = 6
    /// A card's margin above and below (`:430-433`).
    static let cardMargin: CGFloat = 4
    /// The building card's row: 44 high, the spinner 8 in, the label 8 after it (`:368-374`).
    static let cardLoadingHeight: CGFloat = 44
    static let cardLoadingInset: CGFloat = 8                  // p2
    /// The error box: corner 12, margins 8, min height 52 (`:105`, `:109`, `:126`).
    static let errorCorner: CGFloat = 12
    static let errorPadding: CGFloat = 8                      // p2
    static let errorMinHeight: CGFloat = 52
    /// Compose's glyph: 16 pt, 8 before the text (`CometChatAIAssistantBubble.kt:481`, `:487`).
    static let errorGlyph: CGFloat = 16
    static let errorGlyphGap: CGFloat = 8
    /// The thinking label's shimmer: a mask whose band sweeps across in 1.4 s, its alpha 0.25 at the
    /// edges and 0.9 at the peak (`CometChatStreamBubble.swift:538-580`). A mask's alpha, not a
    /// colour — v5 notes the same (`:534-537`).
    static let shimmerDuration: Double = 1.4
    static let shimmerEdgeAlpha: Double = 0.25
    static let shimmerPeakAlpha: Double = 0.9
    /// The copy button under a finished reply: 25 × 25, 8 above and below, 10 in
    /// (`UIView+Extensions.swift:171-172`, `:219-221`).
    static let copySide: CGFloat = 25
    static let copyInsets = EdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 0)
}

extension EnvironmentValues {
    /// Draws a card block from its JSON — a test's stand-in. `nil`, the default: the card bubble's
    /// renderer (`CardSchemaView`, `AUTO` theme), its actions going out as `CardActionClicked`
    /// (Compose `:285-306`, `:355-376`).
    @Entry var cometChatAIAssistantCardRenderer: ((_ json: String, _ message: ChatMessage) -> AnyView)? = nil
}

/// An AI assistant reply — Compose's `CometChatAIAssistantBubble`, public as Compose's is. A final
/// reply walks its elements (or draws its text); the streaming placeholder shows the thinking label,
/// then its blocks as they arrive, or the error box when the stream breaks.
///
/// `style` is read only when this view is drawn directly: the list's factory always passes none (L13).
public struct CometChatAIAssistantBubble: View {
    let message: ChatMessage
    let style: AIAssistantBubbleStyle?

    public init(message: ChatMessage, style: AIAssistantBubbleStyle? = nil) {
        self.message = message
        self.style = style
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.cometChatMessageListWidth) private var listWidth

    var resolved: ResolvedAIAssistantBubbleStyle {
        ResolvedAIAssistantBubbleStyle(style, theme: theme, colorScheme: colorScheme, dynamicTypeSize: dynamicTypeSize)
    }

    public var body: some View {
        let s = resolved
        Group {
            if let stream = message.assistant?.stream {
                streaming(stream.display(fallbackText: message.text), s)
            } else {
                final(s)
            }
        }
        .background(s.backgroundColor, in: RoundedRectangle(cornerRadius: s.cornerRadius))
        .overlay {
            if s.borderWidth > 0 {
                RoundedRectangle(cornerRadius: s.cornerRadius).strokeBorder(s.borderColor, lineWidth: s.borderWidth)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cometchat.message.ai")
    }

    // MARK: Final reply — Compose's `StaticMode` (`:313-383`)

    private func final(_ s: ResolvedAIAssistantBubbleStyle) -> some View {
        let elements = message.assistant?.elements ?? []
        return VStack(alignment: .leading, spacing: AIAssistantBubbleMetrics.staticSpacing) {
            if elements.isEmpty {
                markdown(message.text ?? "", s)
            } else {
                ForEach(Array(elements.enumerated()), id: \.offset) { _, element in
                    switch element {
                    case .text(let text): markdown(text, s)
                    case .card(let json): card(json)
                    case .unknown: EmptyView()            // skipped silently (`:377`)
                    }
                }
            }
        }
        .padding(AIAssistantBubbleMetrics.staticInsets)
        .frame(maxWidth: AIAssistantBubbleMetrics.maxWidth(listWidth: listWidth), alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Streaming placeholder — Compose's `StreamingMode` (`:134-259`)

    @ViewBuilder
    private func streaming(_ display: AIAssistantStream.Display, _ s: ResolvedAIAssistantBubbleStyle) -> some View {
        VStack(alignment: .leading, spacing: AIAssistantBubbleMetrics.streamSpacing) {
            switch display {
            case .thinking:
                AIAssistantThinkingLabel(style: s)
            case .streaming(let blocks, let fallback):
                streamed(blocks, fallback: fallback, s)
            case .interrupted(let blocks, let fallback):
                streamed(blocks, fallback: fallback, s)
                AIAssistantErrorBox(style: s)
            }
        }
        .padding(AIAssistantBubbleMetrics.streamInsets)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The blocks in arrival order; the placeholder's text when none arrived yet (`:233-238`, `:247-254`).
    @ViewBuilder
    private func streamed(_ blocks: [AIAssistantStream.Block], fallback: String,
                          _ s: ResolvedAIAssistantBubbleStyle) -> some View {
        ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
            switch block {
            case .text(_, let text): markdown(text, s)
            case .cardLoading(_, let label): AIAssistantCardLoading(label: label)
            case .cardRendered(_, let json): card(json)
            }
        }
        if blocks.isEmpty && !fallback.isEmpty {
            markdown(fallback, s)
        }
    }

    // MARK: Blocks

    /// Markdown through `AIMarkdown` — the text bubble's blocks (B5; reused, not redrawn) plus the
    /// headings, tables and copyable code blocks Markwon gives Android's assistant bubble
    /// (`AIMarkdownBlocks`). Nothing when empty, as Compose's `MarkdownContent` sets nothing for
    /// empty text (`:552-555`).
    @ViewBuilder
    private func markdown(_ text: String, _ s: ResolvedAIAssistantBubbleStyle) -> some View {
        if !text.isEmpty {
            AIMarkdownBlocks(blocks: AIMarkdown.blocks(text), style: s,
                             taps: TextBubbleTaps(mentions: [], onLinkClick: nil, onMentionClick: nil,
                                                  onMentionAllClick: nil))
                .accessibilityIdentifier("cometchat.message.ai.text")
        }
    }

    @ViewBuilder
    private func card(_ json: String) -> some View {
        if !json.isEmpty {
            AIAssistantCardBlock(json: json, message: message)
        }
    }
}

// MARK: - Pieces

/// "Thinking..." under v5's shimmer: a band of alpha sweeping left to right over the label, which is
/// otherwise at a quarter (`CometChatStreamBubble.swift:533-581`); right to left under a right-to-left
/// layout. Still under Reduce Motion.
struct AIAssistantThinkingLabel: View {
    let style: ResolvedAIAssistantBubbleStyle
    @State private var phase: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        Text(CometChatStrings.aiThinking)
            .font(style.shimmerTextFont)
            .foregroundStyle(style.shimmerTextColor)
            .mask {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Color.black.opacity(reduceMotion ? AIAssistantBubbleMetrics.shimmerPeakAlpha
                                                         : AIAssistantBubbleMetrics.shimmerEdgeAlpha)
                        if !reduceMotion {
                            LinearGradient(colors: [.black.opacity(AIAssistantBubbleMetrics.shimmerEdgeAlpha),
                                                    .black.opacity(AIAssistantBubbleMetrics.shimmerPeakAlpha),
                                                    .black.opacity(AIAssistantBubbleMetrics.shimmerEdgeAlpha)],
                                           startPoint: .leading, endPoint: .trailing)
                                .frame(width: g.size.width)
                                // The band's peak runs from −½ to 1½ widths (locations −1…0 → 1…2),
                                // with the reading direction.
                                .offset(x: (layoutDirection == .rightToLeft ? -1 : 1) * (2 * phase - 1) * g.size.width)
                        }
                    }
                }
            }
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: AIAssistantBubbleMetrics.shimmerDuration).repeatForever(autoreverses: false)) {
                    phase = 1
                }
            }
            .accessibilityIdentifier("cometchat.message.ai.thinking")
    }
}

/// The interrupted stream's box: Compose's glyph and text, v5's box.
struct AIAssistantErrorBox: View {
    let style: ResolvedAIAssistantBubbleStyle

    var body: some View {
        HStack(spacing: AIAssistantBubbleMetrics.errorGlyphGap) {
            Image(systemName: "exclamationmark.circle")
                .resizable()
                .scaledToFit()
                .frame(width: AIAssistantBubbleMetrics.errorGlyph, height: AIAssistantBubbleMetrics.errorGlyph)
                .foregroundStyle(style.errorIconTint)
                .accessibilityHidden(true)                  // Compose: `contentDescription = null`
            Text(CometChatStrings.aiStreamInterrupted)
                .font(style.errorTextFont)
                .foregroundStyle(style.errorTextColor)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AIAssistantBubbleMetrics.errorPadding)
        .frame(maxWidth: .infinity, minHeight: AIAssistantBubbleMetrics.errorMinHeight, alignment: .leading)
        .background(style.errorBackgroundColor,
                    in: RoundedRectangle(cornerRadius: AIAssistantBubbleMetrics.errorCorner))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cometchat.message.ai.error")
    }
}

/// A card being built: v5's spinner and label, with the stream's label (its execution text, or the
/// toolkit's fallback — L121).
struct AIAssistantCardLoading: View {
    let label: String
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: AIAssistantBubbleMetrics.cardLoadingInset) {
            ProgressView().controlSize(.regular)
            Text(label)
                .font(theme.typography.caption1Regular)
                .foregroundStyle(theme.colors(for: colorScheme).textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, AIAssistantBubbleMetrics.cardLoadingInset)
        .frame(height: AIAssistantBubbleMetrics.cardLoadingHeight)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cometchat.message.ai.cardLoading")
    }
}

/// A card: centred, at most 65 % of the list's width (Compose `:285-306`), drawn by the cards
/// renderer (`cometChatAIAssistantCardRenderer`). Its actions go out as the `CardActionClicked` UI
/// event, never a list callback (L9) — the renderer's to wire.
struct AIAssistantCardBlock: View {
    let json: String
    let message: ChatMessage
    @Environment(\.cometChatAIAssistantCardRenderer) private var renderer
    @Environment(\.cometChatMessageListWidth) private var listWidth
    @Environment(\.cometChatCardActionClicked) private var busAction

    var body: some View {
        Group {
            if let renderer {
                renderer(json, message)
            } else if !json.isEmpty {
                // The bus only — Compose's AI cards take no callback (L9).
                CardSchemaView(schema: json, listWidth: listWidth,
                               onAction: CometChatCardBubble.action(for: message, onCardAction: nil, bus: busAction))
            } else {
                Color.clear.frame(height: 0)
            }
        }
        .frame(maxWidth: AIAssistantBubbleMetrics.cardMaxWidth(listWidth: listWidth))
        .frame(maxWidth: .infinity)
        .padding(.vertical, AIAssistantBubbleMetrics.cardMargin)
        .accessibilityIdentifier("cometchat.message.ai.card")
    }
}

/// The copy button under a finished reply — Compose's `AiCopyButton` (`InternalContentRenderer.kt:2157-2180`):
/// outside the bubble, so a group's filled container does not paint behind it; the tap copies the
/// reply's text and shows nothing (Compose has no feedback — v5's "Copied" fade is not taken). v5's look:
/// its `copyButton` art, 25 × 25 (`UIView+Extensions.swift:159-175`). The row decides when it shows
/// (`AIAssistantReply.copyText`).
struct AIAssistantCopyButton: View {
    let text: String
    var copy: @MainActor (String) -> Void = { AIAssistantCopyButton.toPasteboard($0) }

    /// Compose's `setPrimaryClip(ClipData.newPlainText("AI Response", text))` (`:2170-2172`).
    static func toPasteboard(_ text: String, _ pasteboard: UIPasteboard = .general) { pasteboard.string = text }

    var body: some View {
        Button { copy(text) } label: {
            Image(CometChatAsset.copy)
                .resizable()
                .scaledToFit()
                .frame(width: AIAssistantBubbleMetrics.copySide, height: AIAssistantBubbleMetrics.copySide)
        }
        .buttonStyle(.plain)
        .padding(AIAssistantBubbleMetrics.copyInsets)
        .accessibilityLabel(CometChatStrings.a11yCopy)
        .accessibilityIdentifier("cometchat.message.ai.copy")
    }
}

// MARK: - Previews

#Preview("AI assistant — final, thinking, streaming, interrupted") {
    let reply = { (id: MessageID, text: String?, assistant: AIAssistantReply) in
        ChatMessage(id: id, kind: .aiAssistant, conversationID: "c", sender: ChatMessage.sampleAlice,
                    sentAt: ChatMessage.sampleNow, text: text, assistant: assistant)
    }
    VStack(alignment: .leading, spacing: 12) {
        CometChatAIAssistantBubble(message: reply(1, "Here is **the plan**:\n- one\n- two", AIAssistantReply()))
        CometChatAIAssistantBubble(message: reply(2, nil, AIAssistantReply(stream: AIAssistantStream(runID: 1))))
        CometChatAIAssistantBubble(message: reply(3, nil, AIAssistantReply(stream: AIAssistantStream(
            runID: 2, blocks: [.text(id: "text_0", markdown: "Looking that up")], hasRunStarted: true))))
        CometChatAIAssistantBubble(message: reply(4, nil, AIAssistantReply(stream: AIAssistantStream(
            runID: 3, blocks: [.text(id: "text_0", markdown: "Partial answer")], hasRunStarted: true, isInterrupted: true))))
    }
    .padding()
}
