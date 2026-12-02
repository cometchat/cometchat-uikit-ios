import SwiftUI
import CometChatCore

// The text bubble (bubbles.md §4.1). Behaviour is Compose's `CometChatTextBubble`
// (`shared/messagebubble/ui/CometChatTextBubble.kt`, `MarkdownSegments.kt` at ff3d94b42);
// the look is v5's (`Components/Shared/Views/Text Bubble/CometChatTextBubble.swift`,
// `MessagesDataSource.swift:1076-1144` at origin/master-v5).
//
//   content        insets p3 top / leading / trailing, 0 bottom — the status line supplies
//   │              the bottom (v5 `:83-94`)
//   └─ blocks      one per markdown block, 8 apart around a code block or a quote (v5's stack
//                  spacing, `:31-37`), flush otherwise
//      ├─ paragraph      the text, markdown and mentions marked (B5)
//      ├─ list item      "• " / "N. " then the text, 8 leading, 2 above and below (Compose
//      │                 `MarkdownSegments.kt:188`; v5 draws no list)
//      ├─ code block     corner 8, padding 12, min width 80, monospaced one point below the
//      │                 body (v5 `:654-748`); Android's language label above the code
//      ├─ block quote    corner 8, bar 3 wide, 8 bar-to-text, text 8 / 12 (v5 `:965-1142`)
//      └─ translation    only with `translatedText` (ENG-57995): UIKit's look
//                        (`CometChatUIKit/…/TextBubbleView.swift:39-69`, `:100-112`) in Compose's
//                        place, under the text (`TranslationSection`, `CometChatTextBubble.kt:246-251`)
//         ├─ separator   1 pt, `separatorColor`, 8 under the text, the content's width
//         ├─ translated  4 under, the body font and text colour
//         └─ caption     4 under, the row's time font and colour, one line
//
// Strings: none of its own (B9). The text and its translation are the message's; the
// translation's caption is the mapper's (`strings.translated`); the mention names come from the
// mapper's mentions; the list markers are markdown glyphs, as Android draws them.

extension EnvironmentValues {
    /// The logged-in user's uid — who "self" is when the text bubble styles a mention. The
    /// message list sets it from its `currentUserID`.
    @Entry public var cometChatLoggedInUserID: String? = nil
    /// What a tap on a user mention does beyond the bubble's own `onMentionClick` — the connected
    /// list's "open that user's chat" (GA plan D5, the React UI Kit's rule; android-bugs.md L313).
    /// Runs **as well as** an integrator's `onMentionClick`, never instead; mention-all never
    /// reaches it. `nil` in the pure layer, where nothing is connected.
    @Entry package var cometChatMentionOpensChat: (@MainActor @Sendable (ChatUser, ChatMessage) -> Void)? = nil
}

/// Text messages — markdown, mentions, code and quotes (bubbles.md §4.1, B5).
///
/// The callbacks are Compose's `CometChatTextBubble` parameters (`CometChatTextBubble.kt:129-132`).
/// Neither toolkit's list passes them: a tapped link opens through the environment's
/// `openURL`, as Android starts an `ACTION_VIEW` intent (`:578-587`). A tapped user mention
/// opens that user's chat in the connected list (``EnvironmentValues/cometChatMentionOpensChat``,
/// GA plan D5); `onMentionClick` runs as well when it is set.
public struct TextBubbleFactory: BubbleFactory {
    /// A tapped markdown link, `https://` added when it has no scheme (`:575-577`). `nil`
    /// opens it through `openURL`.
    public let onLinkClick: (@MainActor @Sendable (URL) -> Void)?
    /// A tapped mention of a user — as well as, in the connected list, opening their chat.
    public let onMentionClick: (@MainActor @Sendable (ChatUser) -> Void)?
    /// A tapped mention-all. `nil` leaves it inert.
    public let onMentionAllClick: (@MainActor @Sendable () -> Void)?

    public init(onLinkClick: (@MainActor @Sendable (URL) -> Void)? = nil,
                onMentionClick: (@MainActor @Sendable (ChatUser) -> Void)? = nil,
                onMentionAllClick: (@MainActor @Sendable () -> Void)? = nil) {
        self.onLinkClick = onLinkClick
        self.onMentionClick = onMentionClick
        self.onMentionAllClick = onMentionAllClick
    }

    public var kind: MessageKind { .text }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        AnyView(CometChatTextBubble(message: message, alignment: alignment, onLinkClick: onLinkClick,
                                    onMentionClick: onMentionClick, onMentionAllClick: onMentionAllClick))
    }
}

/// A text message's content — Compose's `CometChatTextBubble`, the view the text factory
/// draws, public as Compose's is.
///
/// Style: `style` over the row's `textBubbleStyle` (the list's incoming / outgoing
/// `MessageBubbleStyle`), over the row's text colour and font, over v5's defaults.
public struct CometChatTextBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let style: TextBubbleStyle?
    let onLinkClick: (@MainActor @Sendable (URL) -> Void)?
    let onMentionClick: (@MainActor @Sendable (ChatUser) -> Void)?
    let onMentionAllClick: (@MainActor @Sendable () -> Void)?

    public init(message: ChatMessage, alignment: MessageAlignment, style: TextBubbleStyle? = nil,
                onLinkClick: (@MainActor @Sendable (URL) -> Void)? = nil,
                onMentionClick: (@MainActor @Sendable (ChatUser) -> Void)? = nil,
                onMentionAllClick: (@MainActor @Sendable () -> Void)? = nil) {
        self.message = message
        self.alignment = alignment
        self.style = style
        self.onLinkClick = onLinkClick
        self.onMentionClick = onMentionClick
        self.onMentionAllClick = onMentionAllClick
    }

    @Environment(\.cometChatMessageBubbleStyle) private var bubbleStyle
    @Environment(\.cometChatLoggedInUserID) private var loggedInUserID
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openURL) private var openURL
    @Environment(\.cometChatMentionOpensChat) private var mentionOpensChat

    /// `style` over the row's `textBubbleStyle`, still sparse.
    private var sparse: TextBubbleStyle {
        (style ?? TextBubbleStyle()).merged(over: bubbleStyle?.textBubbleStyle)
    }

    var resolved: ResolvedTextBubbleStyle {
        ResolvedTextBubbleStyle(sparse, alignment: alignment, bubble: bubbleStyle, theme: theme,
                                colorScheme: colorScheme, dynamicTypeSize: dynamicTypeSize)
    }

    /// The translation drawn under the text — `nil` when the message has none.
    private var translation: TextBubbleTranslation? {
        TextBubbleTranslation(message, sparse, alignment: alignment, bubble: bubbleStyle, theme: theme,
                              colorScheme: colorScheme)
    }

    /// The blocks, formatters first then markdown (B5): the mapper's mentions laid out as the
    /// mentions formatter lays them out, and the markdown parsed from that text.
    var blocks: [BubbleMarkdown.Block] {
        BubbleMarkdown.blocks(BubbleMentions.formattedText(
            message.text ?? "", mentions: message.mentions, alignment: alignment.formatting,
            loggedInUserID: loggedInUserID))
    }

    public var body: some View {
        let s = resolved
        let message = message
        let opensChat = mentionOpensChat.map { open in { @MainActor @Sendable (user: ChatUser) in open(user, message) } }
        let taps = TextBubbleTaps(mentions: message.mentions, onLinkClick: onLinkClick,
                                  onMentionClick: onMentionClick, onMentionAllClick: onMentionAllClick,
                                  onMentionOpensChat: opensChat)
        TextBubbleBlocks(blocks: blocks, style: s, taps: taps, translation: translation)
            .padding(TextBubbleMetrics.insets)
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.openURL, OpenURLAction { url in
                taps.route(url, open: { openURL($0) })
                return .handled
            })
    }
}

// MARK: - Metrics

/// v5's measurements (`CometChatTextBubble.swift`); padding tokens named as v5 names them.
enum TextBubbleMetrics {
    /// `p3` top / leading / trailing, 0 bottom (`:83-94`).
    static let insets = EdgeInsets(top: 12, leading: 12, bottom: 0, trailing: 12)
    /// The stack's spacing, around a code block or a quote (`:31-37`).
    static let containerSpacing: CGFloat = 8          // p2
    static let codeCorner: CGFloat = 8                // `:663`
    static let codePadding: CGFloat = 12              // `:724-729`
    static let codeMinWidth: CGFloat = 80             // `:740`
    /// Android's language label: 8 above, 12 at the sides (`CometChatTextBubble.kt:840`).
    static let languageInsets = EdgeInsets(top: 8, leading: 12, bottom: 0, trailing: 12)
    static let quoteCorner: CGFloat = 8               // `:973`
    static let quoteBarWidth: CGFloat = 3             // `:1012`
    static let quoteBarToText: CGFloat = 8            // `:1017`
    /// Text inset 8 above and below, 12 trailing (`:1124-1126`).
    static let quoteTextInsets = EdgeInsets(top: 8, leading: 3 + 8, bottom: 8, trailing: 12)
    /// Compose's list row: 8 leading, 2 above and below (`MarkdownSegments.kt:188`).
    static let listItemInsets = EdgeInsets(top: 2, leading: 8, bottom: 2, trailing: 0)
    /// The translation's separator: 1 pt, `p2` under the text, then `p1` between its parts —
    /// UIKit's `TextBubbleView` (`:55`, `:58`, `:68`).
    static let translationSeparatorHeight: CGFloat = 1
    static let translationSpacing: CGFloat = 4        // p1
}

// MARK: - Translation

/// A translated message's section under its text (ENG-57995), every drawn value decided: the
/// separator, the translation, and the mapper's caption under it ("Translated message").
struct TextBubbleTranslation {
    let text: String
    /// `strings.translated`; `nil` draws no caption.
    let caption: String?
    /// `separatorColor`, else `neutral400` incoming — v5's (`CometChatMessageTranslationStyle.swift:98`),
    /// since UIKit's `strokeDefault` is the incoming bubble's own `neutral300` (ENG-58015) — and
    /// UIKit's white 20 % outgoing (`MessageListStyle.swift:375`).
    let separatorColor: Color
    /// The row's time font and colour, as UIKit's caption (`TextBubbleView.swift:108-109`).
    let captionFont: Font
    let captionColor: Color

    /// `nil` when `message` has no ``ChatMessage/translatedText`` (the Translate option writes it).
    /// `s` is the bubble's sparse style, `bubble` the row's.
    init?(_ message: ChatMessage, _ s: TextBubbleStyle, alignment: MessageAlignment,
          bubble: ResolvedMessageBubbleStyle?, theme: CometChatTheme, colorScheme: ColorScheme) {
        guard let text = message.translatedText else { return nil }
        self.text = text
        caption = message.strings.translated
        let c = theme.colors(for: colorScheme)
        separatorColor = s.separatorColor ?? (alignment == .outgoing
            ? CometChatColorScheme.color(CometChatPalette.color(.messageQuoteOutgoingBackground,
                                                                colorScheme == .dark ? .dark : .light))
            : c.neutral400)
        let row = bubble ?? ResolvedMessageBubbleStyle(MessageBubbleStyle(), alignment: alignment, theme: theme,
                                                       colorScheme: colorScheme)
        captionFont = row.timeFont
        captionColor = row.timeTextColor
    }
}

// MARK: - Taps

/// Where a tap on a link run goes. A markdown link is a real URL; a mention is a
/// `cometchat-mention://<offset>` URL naming the mention by its token's offset in the text.
struct TextBubbleTaps {
    static let mentionScheme = "cometchat-mention"

    let mentions: [CometChatMention]
    let onLinkClick: (@MainActor @Sendable (URL) -> Void)?
    let onMentionClick: (@MainActor @Sendable (ChatUser) -> Void)?
    let onMentionAllClick: (@MainActor @Sendable () -> Void)?
    /// The connected list's "open that user's chat" (``EnvironmentValues/cometChatMentionOpensChat``),
    /// bound to the bubble's message. Called after `onMentionClick`, for user mentions only.
    var onMentionOpensChat: (@MainActor @Sendable (ChatUser) -> Void)? = nil

    /// Whether `mention` is tappable: only when something answers it.
    func isTappable(_ mention: CometChatMention) -> Bool {
        mention.isMentionAll ? onMentionAllClick != nil : (onMentionClick != nil || onMentionOpensChat != nil)
    }

    static func mentionURL(_ mention: CometChatMention) -> URL? {
        URL(string: "\(mentionScheme)://\(mention.sourceRange.lowerBound)")
    }

    /// A markdown link's target: `https://` added when there is no `://` (Compose `:575-577`).
    static func linkURL(_ raw: String) -> URL? {
        URL(string: raw.contains("://") ? raw : "https://\(raw)")
    }

    @MainActor
    func route(_ url: URL, open: (URL) -> Void) {
        if url.scheme == Self.mentionScheme {
            guard let offset = url.host().flatMap(Int.init),
                  let mention = mentions.first(where: { $0.sourceRange.lowerBound == offset }) else { return }
            if mention.isMentionAll { onMentionAllClick?() }
            else if let user = BubbleMentions.user(of: mention) {
                onMentionClick?(user)
                onMentionOpensChat?(user)
            }
            return
        }
        if let onLinkClick { onLinkClick(url) } else { open(url) }
    }
}

// MARK: - Runs

/// Core's marks as SwiftUI attributes (v5's look for each):
/// bold / italic — the body font's traits (`RichTextFormatterManager.swift:1800-1990`);
/// inline code — monospaced one point below the body, `codeBackground` behind, v5's accent
/// text (`:1636-1700`); underline and strikethrough — single lines; a markdown link —
/// underlined in the link colour (`CometChatTextBubble.swift:641-643`); a mention — the
/// formatter's slot's colour over its 20 % tint, laid on after markdown as Compose lays the
/// formatter's spans over (`CometChatTextBubble.kt:642-663`).
enum TextBubbleRuns {

    @MainActor
    static func swiftUI(_ text: AttributedString, _ s: ResolvedTextBubbleStyle, taps: TextBubbleTaps,
                        theme: CometChatTheme, colorScheme: ColorScheme) -> AttributedString {
        var out = text
        for run in text.runs {
            let range = run.range
            if let formats = run[RichTextFormatsAttribute.self], !formats.isEmpty {
                var font = formats.contains(.inlineCode) ? s.codeFont : s.textFont
                if formats.contains(.bold) { font = font.bold() }
                if formats.contains(.italic) { font = font.italic() }
                if formats.contains(.inlineCode) || formats.contains(.bold) || formats.contains(.italic) {
                    out[range].font = font
                }
                if formats.contains(.inlineCode) {
                    out[range].foregroundColor = s.inlineCodeTextColor
                    out[range].backgroundColor = s.codeBackground
                }
                if formats.contains(.underline) || formats.contains(.link) { out[range].underlineStyle = .single }
                if formats.contains(.strikethrough) { out[range].strikethroughStyle = .single }
                if formats.contains(.link) {
                    out[range].foregroundColor = s.linkColor
                    if let raw = run[CometChatMarkdownLinkAttribute.self], let url = TextBubbleTaps.linkURL(raw) {
                        out[range].link = url
                    }
                }
            }
            if let mention = run[CometChatMentionAttribute.self] {
                let colors = s.mention(run[CometChatMentionStyleSlotAttribute.self],
                                       isSelf: run[CometChatSelfMentionAttribute.self] ?? false,
                                       theme: theme, colorScheme: colorScheme)
                out[range].foregroundColor = colors.text
                out[range].backgroundColor = colors.background
                if taps.isTappable(mention), let url = TextBubbleTaps.mentionURL(mention) {
                    out[range].link = url
                }
            }
        }
        return out
    }
}

// MARK: - Blocks

/// The blocks, laid out as v5's content stack: every block offered the widest block's width,
/// so a quote spans the bubble while text and code keep their own width (`UIStackView`
/// `.fill`, `CometChatTextBubble.swift:31-37`). Media captions reuse it.
struct TextBubbleBlocks: View {
    let blocks: [BubbleMarkdown.Block]
    let style: ResolvedTextBubbleStyle
    let taps: TextBubbleTaps
    /// The text bubble's translation, laid out after the blocks in the same stack so its
    /// separator spans the content. The AI reply's markdown (`AIMarkdownBlocks`) passes none.
    var translation: TextBubbleTranslation? = nil

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        TextBubbleBlockLayout {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                blockView(block)
                    .layoutValue(key: TextBubbleBlockSpacing.self, value: spacing(before: index))
            }
            if let translation {
                // Ideal width 0: the separator takes the content's width and never widens it.
                Rectangle()
                    .fill(translation.separatorColor)
                    .frame(height: TextBubbleMetrics.translationSeparatorHeight)
                    .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity)
                    .accessibilityHidden(true)
                    .layoutValue(key: TextBubbleBlockSpacing.self, value: TextBubbleMetrics.containerSpacing)
                Text(verbatim: translation.text)
                    .font(style.textFont)
                    .foregroundStyle(style.textColor)
                    .multilineTextAlignment(.leading)
                    .layoutValue(key: TextBubbleBlockSpacing.self, value: TextBubbleMetrics.translationSpacing)
                if let caption = translation.caption {
                    Text(verbatim: caption)
                        .font(translation.captionFont)
                        .foregroundStyle(translation.captionColor)
                        .lineLimit(1)
                        .layoutValue(key: TextBubbleBlockSpacing.self, value: TextBubbleMetrics.translationSpacing)
                }
            }
        }
    }

    /// 8 when this block or the one before it draws a container, else flush.
    func spacing(before index: Int) -> CGFloat {
        guard index > 0 else { return 0 }
        return blocks[index].isContainer || blocks[index - 1].isContainer ? TextBubbleMetrics.containerSpacing : 0
    }

    @ViewBuilder
    private func blockView(_ block: BubbleMarkdown.Block) -> some View {
        switch block.kind {
        case .paragraph:
            paragraph(block.text)
        case .bulletItem:
            listItem(marker: "• ", block.text)
        case .orderedItem(let number):
            listItem(marker: "\(number). ", block.text)
        case .codeBlock(let language):
            codeBlock(String(block.text.characters), language: language)
        case .blockquote:
            quote(block.text)
        }
    }

    private func paragraph(_ text: AttributedString) -> some View {
        Text(TextBubbleRuns.swiftUI(text, style, taps: taps, theme: theme, colorScheme: colorScheme))
            .font(style.textFont)
            .foregroundStyle(style.textColor)
            .tint(style.linkColor)
            .multilineTextAlignment(.leading)
    }

    private func listItem(marker: String, _ text: AttributedString) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(verbatim: marker).font(style.textFont).foregroundStyle(style.textColor)
            paragraph(text)
        }
        .padding(TextBubbleMetrics.listItemInsets)
    }

    private func codeBlock(_ code: String, language: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if !language.isEmpty {
                Text(verbatim: language)
                    .font(style.languageFont)
                    .foregroundStyle(style.languageColor)
                    .padding(TextBubbleMetrics.languageInsets)
            }
            Text(verbatim: code)
                .font(style.codeFont)
                .foregroundStyle(style.codeTextColor)
                .padding(TextBubbleMetrics.codePadding)
        }
        .frame(minWidth: TextBubbleMetrics.codeMinWidth, alignment: .leading)
        .background(style.codeBackground,
                    in: RoundedRectangle(cornerRadius: TextBubbleMetrics.codeCorner))
    }

    private func quote(_ text: AttributedString) -> some View {
        paragraph(text)
            .padding(TextBubbleMetrics.quoteTextInsets)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(alignment: .leading) {
                Rectangle().fill(style.quoteBarColor).frame(width: TextBubbleMetrics.quoteBarWidth)
            }
            .background(style.quoteBackground)
            .clipShape(RoundedRectangle(cornerRadius: TextBubbleMetrics.quoteCorner))
    }
}

/// The space before a block.
struct TextBubbleBlockSpacing: LayoutValueKey {
    static let defaultValue: CGFloat = 0
}

/// A vertical stack that offers every block the widest block's natural width, capped by the
/// proposal — `UIStackView`'s `.fill` over hugging content.
struct TextBubbleBlockLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = contentWidth(proposal, subviews)
        var height: CGFloat = 0
        for (index, subview) in subviews.enumerated() {
            if index > 0 { height += subview[TextBubbleBlockSpacing.self] }
            height += subview.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = bounds.width
        var y = bounds.minY
        for (index, subview) in subviews.enumerated() {
            if index > 0 { y += subview[TextBubbleBlockSpacing.self] }
            let height = subview.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
            subview.place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading,
                          proposal: ProposedViewSize(width: width, height: height))
            y += height
        }
    }

    private func contentWidth(_ proposal: ProposedViewSize, _ subviews: Subviews) -> CGFloat {
        let limit = proposal.width ?? .infinity
        return subviews.map { min($0.sizeThatFits(.unspecified).width, limit) }.max() ?? 0
    }
}

// MARK: - Previews

#Preview("Text bubble") {
    ScrollView {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(["plain", "mentions", "markdown", "code", "quote", "translated"], id: \.self) { key in
                ForEach(ChatMessage.sampleTextBubbles[key] ?? []) { m in
                    let alignment: MessageAlignment = m.sender == ChatMessage.sampleMe ? .outgoing : .incoming
                    CometChatTextBubble(message: m, alignment: alignment)
                        .background(alignment == .outgoing ? Color.purple : Color(white: 0.9),
                                    in: RoundedRectangle(cornerRadius: 12))
                        .frame(maxWidth: 320, alignment: alignment == .outgoing ? .trailing : .leading)
                }
            }
        }
        .padding()
        .environment(\.cometChatLoggedInUserID, ChatMessage.sampleMe.id)
    }
}
