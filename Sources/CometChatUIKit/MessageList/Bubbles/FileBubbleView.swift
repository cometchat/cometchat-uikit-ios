import UIKit
import CometChatSDK
import CometChatCore

// The file bubble (bubbles.md §4.5, B3). Behaviour is the Kotlin toolkit's at ff3d94b42, which is
// not Compose's:
//
// * `filesbubble/CometChatFilesBubble.kt` (`enableMultipleAttachments` on): every attachment of
//   `resolveAttachments` as a card (`:108`), more than three behind a "Show N more" / "Show less"
//   toggle that stays open across a rebind of the same message (`:112-117`); a tapped card opens
//   **that** file (`:200`, `:308-311`; android-bugs.md L10), and **every card** draws a download
//   icon that saves **its own** file (`:251-264`) — Compose's single-attachment rule (L136, L138)
//   is not the View toolkit's; the caption under the cards.
// * `filebubble/CometChatFileBubble.kt` (off): the message's single attachment only, one row
//   (`:239-258`); the download icon hidden when there is no URL or the sender's local copy exists
//   (`:281-300`); no caption and no "Download All" (`:556-562`).
//
// The look is v5's gallery file stack (`CometChatMultiAttachmentBubbles.swift:555-835`) and classic
// `CometChatFileBubble` (`:107-128`) — the SwiftUI toolkit's measurements (`FileBubbleMetrics`).

enum FileBubbleMetrics {
    static let margins: CGFloat = 4                  // p1
    static let sectionSpacing: CGFloat = 6
    static let cardSpacing: CGFloat = 2
    static let cardHeight: CGFloat = 56
    static let glyphSize: CGFloat = 32
    static let cardInset: CGFloat = 14
    static let textToDownload: CGFloat = 12
    static let downloadControl: CGFloat = 28
    static let downloadGlyph: CGFloat = 20
    static let toggleHeight: CGFloat = 44
    static let legacyWidth: CGFloat = 232
    static let legacyPadding: CGFloat = 8            // p2
    static let legacyDownload: CGFloat = 22
}

@MainActor
final class FileBubbleView: UIView, MessageBubbleContent {
    private let column = UIStackView()
    private let cards = UIStackView()
    let captionStack = UIStackView()
    private var width: NSLayoutConstraint!
    private var message: ChatMessage?
    private var context: MessageBubbleContext?
    private var files: [ChatAttachment] = []
    private var legacy = false
    /// The Kotlin bubble keeps its toggle per message id (`boundMessageId`, `:112-117`).
    private(set) var expanded = false
    private var boundMessageID: MessageID?
    /// A tapped card's file — the list replaces it in tests; `nil` opens the URL.
    var onOpen: ((ChatAttachment) -> Void)?
    /// A download icon's file — the list replaces it in tests; `nil` saves it with `MediaDownloader`.
    var onDownload: ((ChatAttachment) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        column.axis = .vertical
        column.spacing = FileBubbleMetrics.sectionSpacing
        let m = FileBubbleMetrics.margins
        cometChatEmbed(column, insets: UIEdgeInsets(top: m, left: m, bottom: 0, right: m))
        cards.axis = .vertical
        cards.spacing = FileBubbleMetrics.cardSpacing
        column.addArrangedSubview(cards)
        captionStack.axis = .vertical
        captionStack.alignment = .leading
        column.addArrangedSubview(captionStack)
        width = cards.widthAnchor.constraint(equalToConstant: 210)
        width.isActive = true
        accessibilityIdentifier = "cometchat.message.file"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ message: ChatMessage, _ context: MessageBubbleContext) {
        self.message = message
        self.context = context
        legacy = !context.enableMultipleAttachments
        if message.id != boundMessageID {
            expanded = false
            boundMessageID = message.id
        }
        if legacy {
            files = (message.media?.attachment ?? message.attachments.first).map { [$0] } ?? []
            width.constant = FileBubbleMetrics.legacyWidth - 2 * FileBubbleMetrics.margins
        } else {
            files = message.attachments
            width.constant = MediaBubbleMetrics.gridWidth(listWidth: context.maxBubbleWidth * MessageListMetrics.bubbleWidthDivisor)
        }
        render()
        let caption = legacy ? nil : message.text.flatMap { $0.isEmpty ? nil : $0 }
        captionStack.isHidden = caption == nil
        captionStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if let caption {
            var s = context.style
            s.textFont = UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: 15))
            s.textColor = context.alignment == .right ? context.theme.white : context.theme.textPrimary
            let blocks = BubbleMarkdown.blocks(BubbleMentions.formattedText(
                caption, mentions: message.mentions, alignment: context.alignment.messageAlignment.formatting,
                loggedInUserID: context.currentUserID))
            TextBlocksRenderer.render(blocks, into: captionStack, style: s, alignment: context.alignment,
                                      theme: context.theme, maxWidth: width.constant)
        }
    }

    /// Cards drawn — every file when expanded or at most three, else three (`:124-129`).
    var visibleCount: Int {
        files.count > FileBubbleContent.collapsedCount && !expanded ? FileBubbleContent.collapsedCount : files.count
    }

    private func render() {
        cards.arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard let context else { return }
        let outgoing = context.alignment == .right
        let t = context.theme
        for index in 0..<visibleCount {
            let file = files[index]
            let card = FileCardView(legacy: legacy)
            card.accessibilityIdentifier = "cometchat.message.file.card.\(index)"
            let showsDownload = legacy ? Self.legacyShowsDownload(message: message, file: file) : true
            card.configure(file, outgoing: outgoing, single: files.count == 1, showsDownload: showsDownload, theme: t)
            card.onTap = { [weak self] in self?.open(file) }
            card.onDownload = { [weak self] in self?.download(file) }
            cards.addArrangedSubview(card)
        }
        if !legacy, files.count > FileBubbleContent.collapsedCount {
            let toggle = UIButton(type: .system)
            toggle.accessibilityIdentifier = "cometchat.message.file.toggle"
            let hidden = files.count - visibleCount
            toggle.setTitle(expanded ? CometChatStrings.fileListShowLess : CometChatStrings.fileListShowMore(hidden),
                            for: .normal)
            toggle.setImage(UIImage(systemName: expanded ? "chevron.up" : "chevron.down"), for: .normal)
            toggle.semanticContentAttribute = .forceRightToLeft
            toggle.tintColor = outgoing ? t.white : t.textPrimary
            toggle.titleLabel?.font = UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: 14, weight: .semibold))
            toggle.backgroundColor = outgoing ? t.composerConstant(.bubbleFileCardOutgoing) : t.background2
            toggle.layer.cornerRadius = 4                                                    // r1
            toggle.heightAnchor.constraint(greaterThanOrEqualToConstant: FileBubbleMetrics.toggleHeight).isActive = true
            toggle.addTarget(self, action: #selector(toggled), for: .touchUpInside)
            cards.addArrangedSubview(toggle)
        }
    }

    /// The legacy bubble's icon rule (`CometChatFileBubble.kt:281-300`): hidden with no attachment or
    /// no URL, or when the sender's local copy (`metadata.path`) exists.
    static func legacyShowsDownload(message: ChatMessage?, file: ChatAttachment) -> Bool {
        guard let url = file.url?.absoluteString, !url.isEmpty else { return false }
        if let path = message?.media?.localPath, FileManager.default.fileExists(atPath: path) { return false }
        return true
    }

    @objc private func toggled() {
        expanded.toggle()
        render()
        var view: UIView? = superview
        while let v = view, !(v is UITableView) { view = v.superview }
        UIView.performWithoutAnimation {
            (view as? UITableView)?.beginUpdates()
            (view as? UITableView)?.endUpdates()
        }
    }

    /// Kotlin `openAttachment` (`:308-311`): a file with a URL opens in the platform's viewer.
    private func open(_ file: ChatAttachment) {
        if let onOpen { onOpen(file); return }
        guard let url = file.url, !url.absoluteString.isEmpty else { return }
        UIApplication.shared.open(url)
    }

    /// Kotlin `Utils.downloadFile` with the card's own file, the name falling back to the time.
    private func download(_ file: ChatAttachment) {
        if let onDownload { onDownload(file); return }
        guard let url = file.url?.absoluteString, !url.isEmpty else { return }
        let name = file.fileName.isEmpty ? String(Int64(Date().timeIntervalSince1970 * 1000)) : file.fileName
        MediaDownloader(behavior: .uiKit).download(url: url, fileName: name)
    }

    /// Test seam — the toggle's tap.
    func toggleForTesting() { toggled() }
}

/// One file's card (default) or row (legacy).
@MainActor
final class FileCardView: UIControl {
    let glyph = UIImageView()
    let nameLabel = UILabel()
    let metaLabel = UILabel()
    let downloadButton = UIButton(type: .system)
    var onTap: (() -> Void)?
    var onDownload: (() -> Void)?
    let legacy: Bool
    /// The card itself for VoiceOver: a separate element beside the download button. Listing the
    /// card in its own `accessibilityElements` made the accessibility tree loop — every snapshot of a
    /// screen with a file card timed out.
    private lazy var cardElement: UIAccessibilityElement = {
        let element = UIAccessibilityElement(accessibilityContainer: self)
        element.accessibilityTraits = .button
        return element
    }()

    override func layoutSubviews() {
        super.layoutSubviews()
        cardElement.accessibilityFrameInContainerSpace = bounds
    }

    init(legacy: Bool) {
        self.legacy = legacy
        super.init(frame: .zero)
        let texts = UIStackView(arrangedSubviews: [nameLabel, metaLabel])
        texts.axis = .vertical
        texts.spacing = 2
        texts.isUserInteractionEnabled = false
        let row = UIStackView(arrangedSubviews: [glyph, texts, downloadButton])
        row.alignment = .center
        row.spacing = legacy ? FileBubbleMetrics.legacyPadding : FileBubbleMetrics.cardInset
        row.setCustomSpacing(legacy ? FileBubbleMetrics.legacyPadding : FileBubbleMetrics.textToDownload, after: texts)
        let inset = legacy ? FileBubbleMetrics.legacyPadding : FileBubbleMetrics.cardInset
        cometChatEmbed(row, insets: UIEdgeInsets(top: 8, left: inset, bottom: 8, right: inset))
        let glyphSide = legacy ? 32 : FileBubbleMetrics.glyphSize
        let downloadSide = legacy ? FileBubbleMetrics.legacyDownload : FileBubbleMetrics.downloadControl
        NSLayoutConstraint.activate([
            glyph.widthAnchor.constraint(equalToConstant: glyphSide),
            glyph.heightAnchor.constraint(equalToConstant: glyphSide),
            downloadButton.widthAnchor.constraint(equalToConstant: downloadSide),
            downloadButton.heightAnchor.constraint(equalToConstant: downloadSide),
            heightAnchor.constraint(greaterThanOrEqualToConstant: legacy ? 48 : FileBubbleMetrics.cardHeight),
        ])
        glyph.contentMode = .scaleAspectFit
        nameLabel.lineBreakMode = .byTruncatingMiddle
        metaLabel.numberOfLines = 1
        downloadButton.setImage(UIImage(systemName: "arrow.down.to.line"), for: .normal)
        downloadButton.accessibilityLabel = CometChatStrings.downloadFileAccessibility
        downloadButton.accessibilityIdentifier = "cometchat.message.file.download"
        downloadButton.addTarget(self, action: #selector(downloadTapped), for: .touchUpInside)
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ file: ChatAttachment, outgoing: Bool, single: Bool, showsDownload: Bool,
                   theme t: CometChatUIKitTheme) {
        glyph.image = ComposerFileType(mimeType: file.mimeType, name: file.url?.absoluteString ?? file.fileName).asset.uiImage
        nameLabel.text = file.fileName.isEmpty ? CometChatStrings.fileUnknownName : file.fileName
        let ext = Self.kotlinExtension(file)
        let size = FileBubbleContent.formatSize(file.size)
        metaLabel.text = ext.isEmpty ? size : "\(size) • \(ext)"
        if legacy {
            nameLabel.font = t.bodyMedium
            metaLabel.font = t.caption2Regular
            nameLabel.textColor = outgoing ? t.white : t.neutral900
            metaLabel.textColor = outgoing ? t.white : t.neutral600
            backgroundColor = .clear
        } else {
            nameLabel.font = UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: 15, weight: .medium))
            metaLabel.font = UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: 13))
            nameLabel.textColor = outgoing ? t.white : t.textPrimary
            metaLabel.textColor = outgoing ? t.composerConstant(.bubbleFileMetaOutgoing) : t.textSecondary
            // A single file sits on the bubble itself (`cardColor`, `:162-166`).
            backgroundColor = single ? .clear : (outgoing ? t.composerConstant(.bubbleFileCardOutgoing) : t.background2)
            layer.cornerRadius = 12                                                        // r3
        }
        downloadButton.tintColor = outgoing ? t.white : t.primary
        downloadButton.isHidden = !showsDownload
        isAccessibilityElement = false
        cardElement.accessibilityLabel = "\(nameLabel.text ?? ""), \(metaLabel.text ?? "")"
        accessibilityElements = [cardElement, downloadButton]
    }

    /// The Kotlin card's extension (`:216-221`): the SDK's `fileExtension`, else the name's, else the
    /// URL's before its query — upper-cased.
    static func kotlinExtension(_ file: ChatAttachment) -> String {
        let trimmed = file.fileExtension.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        if !trimmed.isEmpty { return trimmed.uppercased() }
        if let dot = file.fileName.lastIndex(of: "."), file.fileName.index(after: dot) != file.fileName.endIndex {
            return file.fileName[file.fileName.index(after: dot)...].uppercased()
        }
        let path = (file.url?.absoluteString ?? "").components(separatedBy: "?").first ?? ""
        if let dot = path.lastIndex(of: "."), let slash = path.lastIndex(of: "/"), dot > slash {
            return path[path.index(after: dot)...].uppercased()
        }
        return ""
    }

    @objc private func tapped() { onTap?() }
    @objc private func downloadTapped() { onDownload?() }
}
