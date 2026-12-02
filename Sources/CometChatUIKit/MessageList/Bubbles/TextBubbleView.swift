import UIKit
import CometChatSDK
import CometChatCore

// The text bubble (bubbles.md §4.1, §4.14). Behaviour is the Kotlin toolkit's `CometChatTextBubble`
// (`shared/messagebubble/textbubble/CometChatTextBubble.kt:213-420` at ff3d94b42): formatters first,
// markdown parsed from their output (Core's `BubbleMentions` + `BubbleMarkdown`, B5), then the link
// preview **or** the translation. The look is v5's (`CometChatTextBubble.swift`,
// `CometChatLinkPreviewBubble.swift`, `MessageTranslationBubble` at origin/master-v5):
//
//   content      insets p3 top / leading / trailing, 0 bottom — the status line closes it (v5 :83-94)
//   ├─ preview   the link-preview card (Kotlin reads `link-preview`, android-bugs.md L12), 240 wide
//   ├─ blocks    one per markdown block, 8 apart around a code block or a quote (v5 :31-37)
//   └─ translation   separator · translated text · "Text Translated" (Kotlin layout :125-150)

/// v5's measurements (`CometChatTextBubble.swift`).
enum TextBubbleMetrics {
    static let insets = UIEdgeInsets(top: 12, left: 12, bottom: 0, right: 12)     // p3, 0 bottom
    static let containerSpacing: CGFloat = 8                                       // p2
    static let codeCorner: CGFloat = 8
    static let codePadding: CGFloat = 12
    static let codeMinWidth: CGFloat = 80
    static let quoteCorner: CGFloat = 8
    static let quoteBarWidth: CGFloat = 3
    static let listItemInsets = UIEdgeInsets(top: 2, left: 8, bottom: 2, right: 0)
    /// The Kotlin bubble's width with a link preview (`adjustWidthForLinkPreview`, `:411-414`).
    static let linkPreviewWidth: CGFloat = 240
    /// The preview card's width: the bubble's, less its 12 pt insets either side.
    static let linkPreviewCardWidth: CGFloat = linkPreviewWidth - 24
    /// v5's banner (`CometChatLinkPreviewBubble.swift:93-94`).
    static let bannerHeight: CGFloat = 160
    static let faviconSize: CGFloat = 40
}

@MainActor
final class TextBubbleView: UIView, MessageBubbleContent {
    let blocksStack = UIStackView()
    let previewCard = LinkPreviewCardView()
    let translationStack = UIStackView()
    let separator = UIView()
    let translatedLabel = UILabel()
    let translatedCaption = UILabel()
    private let column = UIStackView()
    private var previewWidth: NSLayoutConstraint!

    override init(frame: CGRect) {
        super.init(frame: frame)
        column.axis = .vertical
        column.alignment = .fill
        column.spacing = 0
        cometChatEmbed(column, insets: TextBubbleMetrics.insets)
        blocksStack.axis = .vertical
        blocksStack.alignment = .leading
        translationStack.axis = .vertical
        translationStack.spacing = MessageListMetrics.p1
        translationStack.alignment = .leading
        separator.translatesAutoresizingMaskIntoConstraints = false
        separator.heightAnchor.constraint(equalToConstant: 1).isActive = true
        translatedLabel.numberOfLines = 0
        translatedCaption.numberOfLines = 1
        translationStack.addArrangedSubview(separator)
        translationStack.addArrangedSubview(translatedLabel)
        translationStack.addArrangedSubview(translatedCaption)
        separator.widthAnchor.constraint(equalTo: translationStack.widthAnchor).isActive = true
        column.addArrangedSubview(previewCard)
        column.setCustomSpacing(MessageListMetrics.p2, after: previewCard)
        column.addArrangedSubview(blocksStack)
        column.setCustomSpacing(MessageListMetrics.p2, after: blocksStack)
        column.addArrangedSubview(translationStack)
        previewWidth = previewCard.widthAnchor.constraint(equalToConstant: TextBubbleMetrics.linkPreviewCardWidth)
        previewWidth.isActive = true
        accessibilityIdentifier = "cometchat.message.text"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ message: ChatMessage, _ context: MessageBubbleContext) {
        let s = context.style
        let blocks = BubbleMarkdown.blocks(BubbleMentions.formattedText(
            message.text ?? "", mentions: message.mentions, alignment: context.alignment.messageAlignment.formatting,
            loggedInUserID: context.currentUserID))
        let available = context.maxBubbleWidth - TextBubbleMetrics.insets.left - TextBubbleMetrics.insets.right
        // A tapped mention goes to the list (`MessageBubbleServices.onMentionClick`): the formatter's
        // `onMentionClick` / `onMentionAllClick`, then a user's chat opens (GA plan D5; L313).
        let onMention = context.services.onMentionClick.map { handler in { (m: CometChatMention) in handler(message, m) } }
        TextBlocksRenderer.render(blocks, into: blocksStack, style: s, alignment: context.alignment,
                                  theme: context.theme, maxWidth: available, onMention: onMention)

        // The Kotlin bubble returns after drawing a link preview, so a translated message that also
        // carries one never shows its translation (`:246-258`; android-bugs.md L207).
        if let preview = message.linkPreview {
            previewCard.isHidden = false
            previewWidth.isActive = true
            previewCard.configure(preview, style: s, theme: context.theme)
            translationStack.isHidden = true
            return
        }
        previewCard.isHidden = true
        previewWidth.isActive = false
        if let translated = message.translatedText {
            translationStack.isHidden = false
            separator.backgroundColor = s.separatorColor
            translatedLabel.text = translated
            translatedLabel.font = s.textFont
            translatedLabel.textColor = s.textColor
            translatedLabel.preferredMaxLayoutWidth = available
            translatedCaption.text = message.strings.translated
            translatedCaption.font = s.timeTextFont
            translatedCaption.textColor = s.timeTextColor
        } else {
            translationStack.isHidden = true
        }
    }
}

// MARK: - Blocks

/// Core's markdown blocks as UIKit views — the Kotlin `MarkdownViewRenderer` in v5's look. Shared
/// with the media captions.
@MainActor
enum TextBlocksRenderer {

    static func render(_ blocks: [BubbleMarkdown.Block], into stack: UIStackView, style s: ResolvedBubbleStyle,
                       alignment: MessageBubbleAlignment, theme t: CometChatUIKitTheme, maxWidth: CGFloat,
                       onMention: ((CometChatMention) -> Void)? = nil) {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        var palette = TextPalette(style: s, alignment: alignment, theme: t)
        palette.onMention = onMention
        for (index, block) in blocks.enumerated() {
            let view: UIView
            switch block.kind {
            case .paragraph:
                view = paragraph(block.text, palette, maxWidth: maxWidth)
            case .bulletItem:
                view = listItem("• ", block.text, palette, maxWidth: maxWidth)
            case .orderedItem(let number):
                view = listItem("\(number). ", block.text, palette, maxWidth: maxWidth)
            case .codeBlock:
                view = codeBlock(String(block.text.characters), palette, maxWidth: maxWidth)
            case .blockquote:
                view = quote(block.text, palette, maxWidth: maxWidth)
            }
            stack.addArrangedSubview(view)
            if index > 0, block.isContainer || blocks[index - 1].isContainer {
                stack.setCustomSpacing(TextBubbleMetrics.containerSpacing, after: stack.arrangedSubviews[index - 1])
            }
            if block.isContainer {
                view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
            }
        }
    }

    private static func paragraph(_ text: AttributedString, _ p: TextPalette, maxWidth: CGFloat) -> UILabel {
        let label = MessageLinkLabel()
        label.onMention = p.onMention
        label.attributedText = p.attributed(text)
        label.preferredMaxLayoutWidth = maxWidth
        return label
    }

    private static func listItem(_ marker: String, _ text: AttributedString, _ p: TextPalette,
                                 maxWidth: CGFloat) -> UIView {
        let markerLabel = UILabel()
        markerLabel.text = marker
        markerLabel.font = p.font
        markerLabel.textColor = p.textColor
        markerLabel.setContentHuggingPriority(.required, for: .horizontal)
        let body = paragraph(text, p, maxWidth: maxWidth - TextBubbleMetrics.listItemInsets.left - 16)
        let row = UIStackView(arrangedSubviews: [markerLabel, body])
        row.alignment = .firstBaseline
        let wrap = UIView()
        wrap.cometChatEmbed(row, insets: TextBubbleMetrics.listItemInsets)
        return wrap
    }

    private static func codeBlock(_ code: String, _ p: TextPalette, maxWidth: CGFloat) -> UIView {
        let label = UILabel()
        label.numberOfLines = 0
        label.text = code
        label.font = .cometChatMonospaced(13)          // v5: 14 − 1, monospaced (`:668`)
        label.textColor = p.textColor
        label.preferredMaxLayoutWidth = maxWidth - 2 * TextBubbleMetrics.codePadding
        let box = UIView()
        box.backgroundColor = p.codeBackground
        box.layer.cornerRadius = TextBubbleMetrics.codeCorner
        box.cometChatEmbed(label, insets: UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12))
        box.widthAnchor.constraint(greaterThanOrEqualToConstant: TextBubbleMetrics.codeMinWidth).isActive = true
        return box
    }

    private static func quote(_ text: AttributedString, _ p: TextPalette, maxWidth: CGFloat) -> UIView {
        let box = UIView()
        box.backgroundColor = p.quoteBackground
        box.layer.cornerRadius = TextBubbleMetrics.quoteCorner
        box.clipsToBounds = true
        let bar = UIView()
        bar.backgroundColor = p.quoteBar
        bar.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(bar)
        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(equalTo: box.leadingAnchor), bar.topAnchor.constraint(equalTo: box.topAnchor),
            bar.bottomAnchor.constraint(equalTo: box.bottomAnchor),
            bar.widthAnchor.constraint(equalToConstant: TextBubbleMetrics.quoteBarWidth),
        ])
        let label = paragraph(text, p, maxWidth: maxWidth - 23)
        box.cometChatEmbed(label, insets: UIEdgeInsets(top: 8, left: 3 + 8, bottom: 8, right: 12))
        return box
    }
}

/// The text bubble's colours for one side — v5's defaults (`MessagesDataSource.swift:1076-1144`,
/// `CometChatTextBubble.swift:447-454`), the palette picked from the text colour as well as the
/// side, as the Kotlin renderer picks it (`CometChatTextBubble.kt:276-282`).
@MainActor
struct TextPalette {
    let font: UIFont
    let textColor: UIColor
    let linkColor: UIColor
    let codeBackground: UIColor
    let inlineCodeColor: UIColor
    let quoteBar: UIColor
    let quoteBackground: UIColor
    let alignment: MessageBubbleAlignment
    let theme: CometChatUIKitTheme
    /// What a tapped mention does; `nil` leaves mentions drawn but inert (a caption, a preview).
    var onMention: ((CometChatMention) -> Void)?

    init(style s: ResolvedBubbleStyle, alignment: MessageBubbleAlignment, theme t: CometChatUIKitTheme) {
        font = s.textFont
        textColor = s.textColor
        linkColor = s.linkColor
        self.alignment = alignment
        theme = t
        let outgoing = alignment == .right || Self.isLight(s.textColor)
        codeBackground = outgoing ? t.composerConstant(.bubbleOutgoingCodeBackground) : t.neutral200
        inlineCodeColor = outgoing ? t.white : t.extendedPrimary700
        quoteBar = outgoing ? t.white : t.primary
        quoteBackground = outgoing ? t.composerConstant(.bubbleOutgoingQuoteBackground) : t.white
    }

    /// Kotlin's `isLightColor`: luminance above 0.5 (`:291-292`).
    static func isLight(_ color: UIColor) -> Bool {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard color.getRed(&r, green: &g, blue: &b, alpha: &a), a > 0 else { return false }
        func linear(_ v: CGFloat) -> CGFloat { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b) > 0.5
    }

    /// Core's marks as UIKit attributes: bold / italic traits, inline code, underline, strike, a
    /// markdown link underlined in the link colour, a mention in its slot's colour over 20 %.
    func attributed(_ text: AttributedString) -> NSAttributedString {
        let out = NSMutableAttributedString(string: String(text.characters),
                                            attributes: [.font: font, .foregroundColor: textColor])
        var offset = 0
        for run in text.runs {
            let length = String(text[run.range].characters).utf16.count
            let range = NSRange(location: offset, length: length)
            offset += length
            if let formats = run[RichTextFormatsAttribute.self], !formats.isEmpty {
                var runFont = formats.contains(.inlineCode) ? UIFont.cometChatMonospaced(13) : font
                if formats.contains(.bold) { runFont = runFont.cometChatAdding(.traitBold) }
                if formats.contains(.italic) { runFont = runFont.cometChatAdding(.traitItalic) }
                out.addAttribute(.font, value: runFont, range: range)
                if formats.contains(.inlineCode) {
                    out.addAttribute(.foregroundColor, value: inlineCodeColor, range: range)
                    out.addAttribute(.backgroundColor, value: codeBackground, range: range)
                }
                if formats.contains(.underline) || formats.contains(.link) {
                    out.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: range)
                }
                if formats.contains(.strikethrough) {
                    out.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: range)
                }
                if formats.contains(.link) {
                    out.addAttribute(.foregroundColor, value: linkColor, range: range)
                    // Not `.link`: `UILabel` would draw the run in the system link colour over
                    // `linkColor` (ENG-40694). `MessageLinkLabel` resolves taps from this key.
                    if let raw = run[CometChatMarkdownLinkAttribute.self],
                       let url = URL(string: raw.contains("://") ? raw : "https://\(raw)") {
                        out.addAttribute(.cometChatLinkURL, value: url, range: range)
                    }
                }
            }
            if let mention = run[CometChatMentionAttribute.self] {
                out.addAttribute(.cometChatMention, value: mention, range: range)
                let color = mentionColor(run[CometChatMentionStyleSlotAttribute.self],
                                         isSelf: run[CometChatSelfMentionAttribute.self] ?? false)
                out.addAttribute(.foregroundColor, value: color, range: range)
                out.addAttribute(.backgroundColor, value: color.withAlphaComponent(0.2), range: range)
            }
        }
        return out
    }

    /// v5's bubble mention styles (`CometChatMentionsFormatter.swift:50-70`): someone else in
    /// `primary` (incoming) or `white` (outgoing); the logged-in user and mention-all in `warning`.
    private func mentionColor(_ slot: MentionStyleSlot?, isSelf: Bool) -> UIColor {
        switch slot {
        case .outgoingBubbleSelfTag?, .incomingBubbleSelfTag?: return theme.warning
        case .outgoingBubbleTag?: return theme.primary
        case .incomingBubbleTag?: return theme.white
        default: return isSelf ? theme.warning : (alignment == .right ? theme.white : theme.primary)
        }
    }
}

// MARK: - Link preview

/// The link-preview card — the Kotlin bubble's (`setLinkPreview`, `:370-392`: the banner, else the
/// favicon; the title, description and url) in v5's look (`CometChatLinkPreviewBubble.swift:17-94`,
/// `LinkPreviewBubbleStyle.swift:112-131`): `neutral400` behind (incoming) or `extendedPrimary900`
/// (outgoing), corner r3, the text p2 in, the title Body bold, the rest Caption1. The card's stroke
/// is the Kotlin style's `linkPreviewStroke*`, which the View toolkit applies (android-bugs.md L23).
@MainActor
final class LinkPreviewCardView: UIControl {
    let banner = UIImageView()
    let favicon = UIImageView()
    let titleLabel = UILabel()
    let descriptionLabel = UILabel()
    let urlLabel = UILabel()
    private var url: URL?
    private var tasks: [Task<Void, Never>] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        layer.cornerRadius = 12                                                    // r3
        banner.contentMode = .scaleAspectFill
        banner.clipsToBounds = true
        banner.translatesAutoresizingMaskIntoConstraints = false
        banner.heightAnchor.constraint(equalToConstant: TextBubbleMetrics.bannerHeight).isActive = true
        favicon.contentMode = .scaleAspectFit
        favicon.layer.cornerRadius = 4                                             // r1
        favicon.clipsToBounds = true
        favicon.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            favicon.widthAnchor.constraint(equalToConstant: TextBubbleMetrics.faviconSize),
            favicon.heightAnchor.constraint(equalToConstant: TextBubbleMetrics.faviconSize),
        ])
        titleLabel.numberOfLines = 3
        descriptionLabel.numberOfLines = 4
        urlLabel.numberOfLines = 1
        let texts = UIStackView(arrangedSubviews: [titleLabel, descriptionLabel, urlLabel])
        texts.axis = .vertical
        texts.spacing = MessageListMetrics.p1
        let row = UIStackView(arrangedSubviews: [texts, favicon])
        row.spacing = MessageListMetrics.p1
        row.alignment = .top
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)    // p2
        let column = UIStackView(arrangedSubviews: [banner, row])
        column.axis = .vertical
        column.isUserInteractionEnabled = false
        cometChatEmbed(column)
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
        accessibilityIdentifier = "cometchat.message.linkPreview"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ preview: LinkPreview, style s: ResolvedBubbleStyle, theme t: CometChatUIKitTheme) {
        let outgoing = s.alignment == .right
        backgroundColor = outgoing ? t.extendedPrimary900 : t.neutral400
        layer.borderColor = s.linkPreviewStrokeColor.resolvedColor(with: traitCollection).cgColor
        layer.borderWidth = s.linkPreviewStrokeWidth
        let textColor = outgoing ? t.white : t.neutral900
        titleLabel.text = preview.title
        titleLabel.font = t.bodyBold
        titleLabel.textColor = textColor
        titleLabel.isHidden = preview.title.isEmpty
        descriptionLabel.text = preview.description
        descriptionLabel.font = t.caption1Regular
        descriptionLabel.textColor = textColor
        descriptionLabel.isHidden = preview.description.isEmpty
        urlLabel.text = preview.url
        urlLabel.font = t.caption1Regular
        urlLabel.textColor = textColor
        url = URL(string: preview.url)
        tasks.forEach { $0.cancel() }
        tasks = []
        banner.image = nil
        favicon.image = nil
        let bannerURL = preview.imageURL.flatMap { $0.isEmpty ? nil : URL(string: $0) }
        let faviconURL = preview.faviconURL.flatMap { $0.isEmpty ? nil : URL(string: $0) }
        banner.isHidden = bannerURL == nil
        favicon.isHidden = bannerURL != nil || faviconURL == nil
        load(bannerURL, into: banner)
        if bannerURL == nil { load(faviconURL, into: favicon) }
        accessibilityLabel = [preview.title, preview.description, preview.url].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private func load(_ url: URL?, into view: UIImageView) {
        guard let url else { return }
        tasks.append(Task { [weak view] in
            let image = await CometChatImageLoader.shared.image(for: url)
            guard !Task.isCancelled else { return }
            view?.image = image
        })
    }

    @objc private func tapped() {
        guard let url else { return }
        UIApplication.shared.open(url)
    }
}
