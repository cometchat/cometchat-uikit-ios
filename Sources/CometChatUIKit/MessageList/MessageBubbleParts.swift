import UIKit
import CometChatSDK
import CometChatCore

// The row's default parts, drawn as v5 draws them — the avatar, the sender header, the status line,
// the quote, the reactions and the thread indicator (bubbles.md §3; plan §4 states 11–14, 18–20,
// 40, 45). What each part holds is Core's (`MessageStatusLine`, `ReactionChipLayout`,
// `ChatMessage.showsQuote` / `showsThreadIndicator`), so the two toolkits read one answer; what it
// looks like is v5's, cited per view. The SwiftUI toolkit's twins live in `CometChatUI`
// (`MessageStatusInfoView`, `MessageRowSocial`), which this module does not import.

/// v5's spacing tokens — v6 has none (bubbles.md §3).
enum MessageListMetrics {
    static let p1: CGFloat = 4
    static let p2: CGFloat = 8
    static let p3: CGFloat = 12
    static let p4: CGFloat = 16
    /// The bubble avatar (`CometChatMessageBubble.swift:216`).
    static let avatarSize: CGFloat = 32
    /// The status line's margins: p1 top, 20 leading, p1 bottom, p2 trailing (`MessageUtils.swift:139-157`).
    static let statusInsets = UIEdgeInsets(top: 4, left: 20, bottom: 4, right: 8)
    static let statusMinHeight: CGFloat = 16
    /// v5 pins the receipt to 16 × 16 (`CometChatReceipt.swift:37`).
    static let receiptSide: CGFloat = 16
    /// The bubble's widest share of the list (`CometChatUI` `MessageListContent.swift:234`).
    static let bubbleWidthDivisor: CGFloat = 1.2
}

// MARK: - Avatar

/// v5's bubble avatar — a 32 pt circle, `extendedPrimary500` with white Heading4 bold initials, or
/// the image (`AvatarStyle.swift:14-25`, `MessageBubbleStyle.swift:78`).
@MainActor
final class MessageAvatarView: UIView {
    let initialsLabel = UILabel()
    let imageView = UIImageView()
    private var task: Task<Void, Never>?
    private var loadedURL: URL?

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        layer.cornerRadius = MessageListMetrics.avatarSize / 2
        for v in [initialsLabel, imageView] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
            NSLayoutConstraint.activate([
                v.leadingAnchor.constraint(equalTo: leadingAnchor), v.trailingAnchor.constraint(equalTo: trailingAnchor),
                v.topAnchor.constraint(equalTo: topAnchor), v.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
        }
        initialsLabel.textAlignment = .center
        initialsLabel.adjustsFontSizeToFitWidth = true
        initialsLabel.minimumScaleFactor = 0.3
        imageView.contentMode = .scaleAspectFill
        imageView.isHidden = true
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(name: String, url: URL?, theme: CometChatUIKitTheme) {
        backgroundColor = theme.avatarFallbackBackground
        initialsLabel.font = theme.heading4Bold
        initialsLabel.textColor = theme.avatarFallbackText
        initialsLabel.text = CometChatMessageHeader.initials(for: name)
        load(url)
    }

    private func load(_ url: URL?) {
        guard url != loadedURL else { return }
        loadedURL = url
        task?.cancel()
        imageView.image = nil
        imageView.isHidden = true
        guard let url else { return }
        task = Task { [weak self] in
            let image = await CometChatImageLoader.shared.image(for: url)
            guard !Task.isCancelled, let self, let image else { return }
            self.imageView.image = image
            self.imageView.isHidden = false
        }
    }

    /// Clears the in-flight load — the wrong face must never land on a reused row (traps.md).
    func reset() {
        task?.cancel()
        task = nil
        loadedURL = nil
        imageView.image = nil
        imageView.isHidden = true
    }
}

// MARK: - Header

/// The sender's name over an incoming bubble in a group, and with `.top` the time — the Kotlin
/// toolkit's `bindHeaderView` (`InternalContentRenderer.kt:847-893`) in v5's look (Caption1 medium,
/// `primary`; `MessageBubbleStyle.swift:21-27`), p1 above the bubble (`CometChatMessageBubble.swift:331`).
@MainActor
final class MessageHeaderLabelView: UIView {
    let nameLabel = UILabel()
    let timeLabel = UILabel()
    private let stack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        stack.axis = .horizontal
        stack.spacing = 5      // Android's 5 dp (`InternalContentRenderer.kt:1795`); v5 draws no header time
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor), stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -MessageListMetrics.p1),
        ])
        nameLabel.numberOfLines = 1
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.adjustsFontForContentSizeCategory = true
        timeLabel.numberOfLines = 1
        stack.addArrangedSubview(nameLabel)
        stack.addArrangedSubview(timeLabel)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(name: String?, time: String?, style: ResolvedBubbleStyle, theme: CometChatUIKitTheme) {
        nameLabel.text = name
        nameLabel.isHidden = name == nil
        nameLabel.font = style.headerTextFont
        nameLabel.textColor = style.headerTextColor
        timeLabel.text = time
        timeLabel.isHidden = time == nil
        // Compose's `DateStyle.default()` for the header time — v5 has none (`DateStyle.kt:52-58`).
        timeLabel.font = theme.caption1Regular
        timeLabel.textColor = theme.textSecondary
    }
}

// MARK: - Status line

/// A message's status line — pinned / saved glyphs, "edited" and the time, the receipt. What it
/// holds is Core's `MessageStatusLine`; the look is v5's `MessageUtils.buildStatusInfo`
/// (`MessageUtils.swift:139-244`):
///
///     container   trailing row, margins p1 / 20 / p1 / p2                        :139-150
///     └─ pill     min height 16; a sticker's black 60 % fill, corner r2          :152-157, :80-88
///        ├─ pin.fill, bookmark.fill   max(12, time font × 0.9), p1 apart           :196-209
///        ├─ time     Caption2                                                       :167-191
///        └─ receipt  16 × 16 v5 art                                                 :214-234
@MainActor
final class MessageStatusInfoView: UIView {
    let pill = UIView()
    private let stack = UIStackView()
    let pinView = UIImageView(image: UIImage(systemName: "pin.fill"))
    let saveView = UIImageView(image: UIImage(systemName: "bookmark.fill"))
    let timeLabel = UILabel()
    let receiptView = UIImageView()
    private var glyphWidth: [NSLayoutConstraint] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        pill.translatesAutoresizingMaskIntoConstraints = false
        addSubview(pill)
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = MessageListMetrics.p1
        stack.translatesAutoresizingMaskIntoConstraints = false
        pill.addSubview(stack)
        let m = MessageListMetrics.statusInsets
        NSLayoutConstraint.activate([
            pill.topAnchor.constraint(equalTo: topAnchor, constant: m.top),
            pill.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -m.bottom),
            pill.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -m.right),
            pill.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: m.left),
            pill.heightAnchor.constraint(greaterThanOrEqualToConstant: MessageListMetrics.statusMinHeight),
            stack.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: MessageListMetrics.p1),
            stack.trailingAnchor.constraint(equalTo: pill.trailingAnchor, constant: -MessageListMetrics.p1),
            stack.centerYAnchor.constraint(equalTo: pill.centerYAnchor),
            stack.topAnchor.constraint(greaterThanOrEqualTo: pill.topAnchor),
            receiptView.widthAnchor.constraint(equalToConstant: MessageListMetrics.receiptSide),
            receiptView.heightAnchor.constraint(equalToConstant: MessageListMetrics.receiptSide),
        ])
        for glyph in [pinView, saveView] {
            glyph.contentMode = .scaleAspectFit
            let w = glyph.widthAnchor.constraint(equalToConstant: 12)
            glyph.heightAnchor.constraint(equalTo: glyph.widthAnchor).isActive = true
            w.isActive = true
            glyphWidth.append(w)
            stack.addArrangedSubview(glyph)
        }
        pinView.accessibilityLabel = CometChatStrings.pinnedIndicator
        saveView.accessibilityLabel = CometChatStrings.savedIndicator
        timeLabel.numberOfLines = 1
        timeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        stack.addArrangedSubview(timeLabel)
        receiptView.contentMode = .scaleAspectFit
        stack.addArrangedSubview(receiptView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// v5's `max(12, dateStyle.textFont.pointSize × 0.9)` (`MessageUtils.swift:200`).
    static func glyphSide(for font: UIFont) -> CGFloat { max(12, font.pointSize * 0.9) }

    /// - Parameter showsReceipt: the Kotlin toolkit's `receiptsVisibility` — `hideReceipts` on the
    ///   list hides the receipt (`InternalContentRenderer.kt:1004-1012`; android-bugs.md L5).
    func configure(_ line: MessageStatusLine, style: ResolvedBubbleStyle, showsReceipt: Bool,
                   theme: CometChatUIKitTheme) {
        let side = Self.glyphSide(for: style.timeTextFont)
        glyphWidth.forEach { $0.constant = side }
        pinView.isHidden = !line.indicators.contains(.pinned)
        saveView.isHidden = !line.indicators.contains(.saved)
        pinView.tintColor = style.timeTextColor
        saveView.tintColor = style.timeTextColor
        timeLabel.text = line.timeLabel
        timeLabel.isHidden = line.timeLabel == nil
        timeLabel.font = style.timeTextFont
        timeLabel.textColor = style.timeTextColor
        if showsReceipt, let receipt = line.receipt {
            receiptView.isHidden = false
            receiptView.image = Self.art(receipt)
            receiptView.tintColor = Self.tint(receipt, theme: theme)
            receiptView.accessibilityLabel = CometChatStrings.receiptAccessibilityLabel(receipt)
            receiptView.isAccessibilityElement = true
        } else {
            receiptView.isHidden = true
            receiptView.image = nil
        }
        pill.backgroundColor = style.timePillBackground
        pill.layer.cornerRadius = style.timePillBackground == nil ? 0 : 8      // r2
    }

    /// v5's receipt art (`CometChatReceipt.swift:47-69`); the error mark keeps its own colours.
    static func art(_ state: ReceiptState) -> UIImage { state.art.uiImage }

    /// v5's `ReceiptStyle` tints (`ReceiptStyle.swift:18-22`): `iconTintSecondary` for wait, sent and
    /// delivered, `messageRead` for read.
    static func tint(_ state: ReceiptState, theme: CometChatUIKitTheme) -> UIColor {
        theme.receiptTint(state)
    }
}

// MARK: - Quote

/// The quoted message inside a bubble — v5's `CometChatMessagePreview` with its close button hidden
/// (`CometChatMessagePreview.swift:84-193`), inset p1 on every side (`CometChatMessageBubble.swift:400-404`).
/// Colours follow the sender, not the side (`ChatMessage.quoteIsOwn`; android-bugs.md L106).
@MainActor
final class MessageQuoteView: UIControl {
    private let card = UIView()
    private let accent = UIView()
    let titleLabel = UILabel()
    let subtitleLabel = UILabel()
    let glyphView = UIImageView()
    private var onTap: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        card.translatesAutoresizingMaskIntoConstraints = false
        card.isUserInteractionEnabled = false
        card.clipsToBounds = true
        card.layer.cornerRadius = 12                                   // r3
        addSubview(card)
        accent.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(accent)
        let subtitleRow = UIStackView(arrangedSubviews: [glyphView, subtitleLabel])
        subtitleRow.spacing = MessageListMetrics.p1
        subtitleRow.alignment = .center
        let column = UIStackView(arrangedSubviews: [titleLabel, subtitleRow])
        column.axis = .vertical
        column.spacing = MessageListMetrics.p1
        column.alignment = .leading
        column.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(column)
        glyphView.contentMode = .scaleAspectFit
        let p = MessageListMetrics.self
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: topAnchor, constant: p.p1),
            card.leadingAnchor.constraint(equalTo: leadingAnchor, constant: p.p1),
            card.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -p.p1),
            card.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -p.p1),
            accent.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            accent.topAnchor.constraint(equalTo: card.topAnchor),
            accent.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            accent.widthAnchor.constraint(equalToConstant: 4),
            column.leadingAnchor.constraint(equalTo: accent.trailingAnchor, constant: p.p2),
            column.topAnchor.constraint(equalTo: card.topAnchor, constant: p.p2),
            column.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -p.p2),
            // v5 pins the line to its hidden close button: 15 wide, p2 from the edge, p1 before it.
            column.trailingAnchor.constraint(lessThanOrEqualTo: card.trailingAnchor, constant: -(p.p2 + 15 + p.p1)),
            glyphView.widthAnchor.constraint(equalToConstant: 12),
            glyphView.heightAnchor.constraint(equalToConstant: 12),
        ])
        titleLabel.numberOfLines = 1
        subtitleLabel.numberOfLines = 1
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
        accessibilityIdentifier = "cometchat.message.quote"
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// v5's two presets (`MessageBubbleStyle.swift:139-157`): others' messages `neutral400`, a
    /// `strokeHighlight` bar, the name in `textHighlight`, the line `textSecondary`; my own white
    /// 20 % with everything `white`.
    func configure(_ quote: QuotedMessage, own: Bool, theme t: CometChatUIKitTheme, onTap: (() -> Void)?) {
        self.onTap = onTap
        card.backgroundColor = own ? t.composerConstant(.messageQuoteOutgoingBackground) : t.neutral400
        accent.backgroundColor = own ? t.white : t.strokeHighlight
        titleLabel.text = quote.title
        titleLabel.font = t.caption1Medium
        titleLabel.textColor = own ? t.white : t.textHighlight
        subtitleLabel.attributedText = NSAttributedString(
            string: String(quote.subtitle.characters),
            attributes: [.font: t.caption1Regular, .foregroundColor: own ? t.white : t.textSecondary])
        if let glyph = quote.glyph, let image = glyph.uiKitImage {
            glyphView.image = image
            glyphView.isHidden = false
        } else {
            glyphView.image = nil
            glyphView.isHidden = true
        }
        glyphView.tintColor = own ? t.white : t.iconTintSecondary
        accessibilityLabel = "\(quote.title), \(String(quote.subtitle.characters))"
    }

    @objc private func tapped() { onTap?() }
}

extension ComposerMessagePreview.TypeGlyph {
    /// v5's quote glyph (`CometChatMessagePreview.swift:160-192`) — the UIKit composer's mapping
    /// (`CometChatMessageComposer+Previews.swift` `replyTypeIcon`), keyed by Core's glyph.
    var uiKitImage: UIImage? {
        switch self {
        case .image: UIImage(systemName: "photo")
        case .video: UIImage(systemName: "video")
        case .audio: UIImage(systemName: "mic.fill")
        case .file, .meeting: UIImage(systemName: "doc.fill")
        case .link: UIImage(systemName: "link")
        case .sticker: CometChatAsset.stickerFilled.uiImage
        case .poll: CometChatAsset.poll.uiImage
        case .collaborativeWhiteboard: CometChatAsset.collaborativeWhiteboard.uiImage
        case .collaborativeDocument: CometChatAsset.collaborativeDocument.uiImage
        case .deleted: CometChatAsset.messageDeleted.uiImage
        }
    }
}

// MARK: - Reactions

/// The reactions under a bubble: at most four chips, then "+N" — Core's `ReactionChipLayout`, the
/// Kotlin toolkit's `CometChatMessageReaction` (`:65-92`), which has **no** add-reaction button
/// (android-bugs.md L108 is Compose's only). v5's chips (`ReactionsButton.swift:62-104`): 24 high,
/// 2 / 8 in, emoji and count p1 apart, 3 apart, pulled 6 up over the bubble's edge
/// (`MessageList + Reactions.swift:74-75`).
@MainActor
final class MessageReactionsView: UIView {
    private let stack = UIStackView()
    var onReactionClick: ((String) -> Void)?
    var onReactionLongClick: ((String) -> Void)?
    var onMoreClick: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        stack.axis = .horizontal
        stack.spacing = 3
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 3),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -3),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ reactions: [ChatReaction], theme t: CometChatUIKitTheme) {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let layout = ReactionChipLayout(reactions)
        for reaction in layout.chips {
            let chip = ReactionChipView(emoji: reaction.emoji, count: "\(reaction.count)", spacing: MessageListMetrics.p1,
                                        active: reaction.reactedByMe, theme: t)
            chip.accessibilityIdentifier = "cometchat.message.reaction.\(reaction.emoji)"
            chip.onTap = { [weak self] in self?.onReactionClick?(reaction.emoji) }
            chip.onLongPress = { [weak self] in self?.onReactionLongClick?(reaction.emoji) }
            stack.addArrangedSubview(chip)
        }
        if layout.hasOverflow {
            let chip = ReactionChipView(emoji: "+", count: "\(layout.overflowCount)", spacing: 0,
                                        active: layout.overflowReactedByMe, theme: t)
            chip.accessibilityIdentifier = "cometchat.message.reaction.more"
            chip.onTap = { [weak self] in self?.onMoreClick?() }
            stack.addArrangedSubview(chip)
        }
    }

    /// The chips drawn, for tests.
    var chipCount: Int { stack.arrangedSubviews.count }
}

@MainActor
final class ReactionChipView: UIControl {
    var onTap: (() -> Void)?
    var onLongPress: (() -> Void)? {
        didSet { longPress.isEnabled = onLongPress != nil }
    }
    private lazy var longPress = UILongPressGestureRecognizer(target: self, action: #selector(pressed(_:)))

    init(emoji: String, count: String, spacing: CGFloat, active: Bool, theme t: CometChatUIKitTheme) {
        super.init(frame: .zero)
        let emojiLabel = UILabel()
        emojiLabel.text = emoji
        emojiLabel.font = t.caption1Regular
        emojiLabel.textColor = t.textPrimary
        let countLabel = UILabel()
        countLabel.text = count
        countLabel.font = t.caption1Regular
        countLabel.textColor = t.textPrimary
        let row = UIStackView(arrangedSubviews: [emojiLabel, countLabel])
        row.spacing = spacing
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MessageListMetrics.p2),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -MessageListMetrics.p2),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 24),
        ])
        // v5's `ReactionsStyle` (`MessageListSocialStyles.swift` defaults): `background1` over a 1.5 pt
        // `background2` border; mine `extendedPrimary100` over 1 pt `extendedPrimary300`; corner r3.
        layer.cornerRadius = 12
        backgroundColor = active ? t.extendedPrimary100 : t.background1
        layer.borderColor = (active ? t.extendedPrimary300 : t.background2).resolvedColor(with: traitCollection).cgColor
        layer.borderWidth = active ? 1 : 1.5
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
        addGestureRecognizer(longPress)
        longPress.isEnabled = false
        isAccessibilityElement = true
        accessibilityTraits = active ? [.button, .selected] : [.button]
        accessibilityLabel = "\(emoji) \(count)"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func tapped() { onTap?() }
    @objc private func pressed(_ g: UILongPressGestureRecognizer) {
        if g.state == .began { onLongPress?() }
    }
}

// MARK: - Thread indicator

/// "N replies" under a bubble — v5's threaded-replies view (`CometChatMessageList.swift:1520-1553`):
/// a 16 pt glyph and the label, s1 apart and s1 in. The text is the mapper's per-toolkit
/// `MessageText.replyCount` (android-bugs.md L19).
@MainActor
final class MessageThreadIndicatorView: UIControl {
    let glyphView = UIImageView()
    let label = UILabel()
    private var onTap: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        let row = UIStackView(arrangedSubviews: [glyphView, label])
        row.spacing = MessageListMetrics.p1
        row.alignment = .center
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MessageListMetrics.p1),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -MessageListMetrics.p1),
            row.topAnchor.constraint(equalTo: topAnchor, constant: MessageListMetrics.p1),
            row.bottomAnchor.constraint(equalTo: bottomAnchor),
            glyphView.widthAnchor.constraint(equalToConstant: 16),
            glyphView.heightAnchor.constraint(equalToConstant: 16),
        ])
        glyphView.contentMode = .scaleAspectFit
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityIdentifier = "cometchat.message.thread"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(text: String, image: UIImage?, style: ResolvedBubbleStyle, onTap: (() -> Void)?) {
        self.onTap = onTap
        glyphView.image = image ?? UIImage(systemName: "arrow.turn.down.right")
        glyphView.tintColor = style.threadImageTint
        label.text = text
        label.font = style.threadTextFont
        label.textColor = style.threadTextColor
        accessibilityLabel = "\(CometChatStrings.threadReplies), \(text)"
    }

    @objc private func tapped() { onTap?() }
}

// MARK: - Moderation

/// The warning under a disapproved text or media message — the Kotlin toolkit's `bindBottomView`
/// (`InternalContentRenderer.kt:1115-1221`): the error-coloured glyph and v5's copy, and the bubble
/// held at **260 pt** for text and **240 pt** for media. Its style is fixed — the bubble style's
/// moderation style is never read (android-bugs.md L111) — and a deleted message keeps it (L110).
/// v5's look (`ModerationStyle.swift:12`): `errorColor100` behind, Caption1 regular.
@MainActor
final class MessageModerationView: UIView {
    let label = UILabel()
    let glyph = UIImageView(image: UIImage(systemName: "exclamationmark.circle"))

    /// The Kotlin toolkit's fixed bubble widths for a disapproved message.
    static let textWidth: CGFloat = 260
    static let mediaWidth: CGFloat = 240

    init(theme t: CometChatUIKitTheme) {
        super.init(frame: .zero)
        backgroundColor = t.composerConstant(.moderationBackground)
        let row = UIStackView(arrangedSubviews: [glyph, label])
        row.spacing = MessageListMetrics.p1
        row.alignment = .top
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MessageListMetrics.p2),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -MessageListMetrics.p2),
            row.topAnchor.constraint(equalTo: topAnchor, constant: MessageListMetrics.p2),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -MessageListMetrics.p2),
            glyph.widthAnchor.constraint(equalToConstant: 16),
            glyph.heightAnchor.constraint(equalToConstant: 16),
        ])
        glyph.tintColor = t.error
        label.text = CometChatStrings.moderationBlockMessage
        label.font = t.caption1Regular
        label.textColor = t.error
        label.numberOfLines = 0
        accessibilityIdentifier = "cometchat.message.moderation"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// The Kotlin rule: text messages 260, the four media types 240, nothing else draws one.
    static func bubbleWidth(for message: ChatMessage) -> CGFloat? {
        guard message.moderation == .disapproved, message.kind.category == "message" else { return nil }
        return message.kind == .text ? textWidth : mediaWidth
    }
}
