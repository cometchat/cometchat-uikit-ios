import UIKit
import CometChatCore

/// A box that holds one piece of a row and can have that piece **replaced** by an integrator's
/// view — the four conversation section slots (surface.md §5.5).
///
/// It exists because a slot view installed over a live subview fights its constraints: the avatar
/// pins 48 × 48 and would force any replacement to 48 × 48, and a hidden empty label pins zero
/// height and would squash one. So the box deactivates what it was pinning, and `reset()` puts it
/// back — a cell is reused, and a slot installed on one row must not survive onto the next.
@objc(CometChatSearchSlotBox)
public final class SearchSlotBox: UIView {

    /// What the box draws by default.
    @objc public let inner: UIView
    private var innerConstraints: [NSLayoutConstraint] = []

    init(_ inner: UIView, insets: UIEdgeInsets = .zero) {
        self.inner = inner
        super.init(frame: .zero)
        inner.translatesAutoresizingMaskIntoConstraints = false
        addSubview(inner)
        innerConstraints = [
            inner.topAnchor.constraint(equalTo: topAnchor, constant: insets.top),
            inner.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -insets.bottom),
            inner.leadingAnchor.constraint(equalTo: leadingAnchor, constant: insets.left),
            inner.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -insets.right),
        ]
        NSLayoutConstraint.activate(innerConstraints)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    /// The inner view's baseline, so a box can sit in a baseline-aligned stack — the message
    /// row's title line puts the date on the title's baseline, as the SwiftUI row does.
    public override var forFirstBaselineLayout: UIView {
        inner.isHidden ? self : inner.forFirstBaselineLayout
    }

    public override var forLastBaselineLayout: UIView {
        inner.isHidden ? self : inner.forLastBaselineLayout
    }

    func install(_ view: UIView) {
        NSLayoutConstraint.deactivate(innerConstraints)
        inner.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: topAnchor),
            view.bottomAnchor.constraint(equalTo: bottomAnchor),
            view.leadingAnchor.constraint(equalTo: leadingAnchor),
            view.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    func reset() {
        inner.isHidden = false
        NSLayoutConstraint.activate(innerConstraints)
    }
}

/// The one row class — v5's three, collapsed into one.
///
/// v5 registered `CometChatListItem`, `CometChatSearchListItemImageVideo` and
/// `CometChatSearchListItemAttachments`, and **that split is why its two media cells ignored
/// `SearchStyle` entirely** and drew with `.label` and raw `systemFont`. D9 corrects that, and
/// one class that reads the style is how.
///
/// Replaceable: `listItemCellClass` on the screen, as `CometChatUsers` has it.
@objc(CometChatSearchListItem)
open class CometChatSearchListItem: UITableViewCell {

    @objc public static let reuseID = "CometChatSearchListItem"

    // MARK: - Views

    @objc public let avatarView = UIImageView()
    @objc public let initialsLabel = UILabel()
    /// One slot, four outcomes — Android's `StatusIndicator`: nothing, the presence dot, or a
    /// private / password group disc with its glyph. **14 pt** here, not the Conversations row's
    /// 12: Search overrides the list item's metrics and v5 §3.2 is what it overrides them to.
    @objc public let statusIndicatorView = UIView()
    @objc public let statusIndicatorImageView = UIImageView()
    @objc public let titleLabel = UILabel()
    @objc public let subtitleLabel = UILabel()
    /// The receipt and the type glyph are **alternatives, never both**: v5 draws the receipt when
    /// the last message is ours and the type glyph otherwise.
    @objc public let receiptView = UIImageView()
    @objc public let messageTypeImageView = UIImageView()
    @objc public let dateLabel = UILabel()
    /// Padded 7 × 3 inside a capsule, as the SwiftUI toolkit's `CometChatBadgeCount`.
    @objc public let badgeLabel: UILabel = UnreadBadgeLabel()
    @objc public let thumbnailView = UIImageView()
    @objc public let extraCountLabel = UILabel()
    /// The audio or document row's 40 × 40 leading icon.
    @objc public let attachmentIconView = UIImageView()
    /// The 45 % scrim behind the `+N` count — over the thumbnail, so a loaded image does not
    /// cover it.
    private let extraCountScrim = UIView()
    /// A single video's play glyph, over its poster.
    private let playGlyphView = UIImageView()

    // MARK: - The four section slots' boxes

    @objc public private(set) var leadingBox: SearchSlotBox!
    @objc public private(set) var titleBox: SearchSlotBox!
    @objc public private(set) var subtitleBox: SearchSlotBox!
    @objc public private(set) var tailBox: SearchSlotBox!

    /// A slot view an integrator installed. Cleared in `prepareForReuse` — **a cell keeps its
    /// subviews**, and this one renders four visually different kinds through one identifier, so
    /// the wrong face next to the wrong name on fast scroll is the trap it is exposed to.
    private var installedSlots: [UIView] = []
    private var installedBoxes: [SearchSlotBox] = []
    private var avatarWidth: NSLayoutConstraint!
    private var thumbnailWidth: NSLayoutConstraint!
    private var row: UIStackView!
    /// Title over subtitle — and, on a text or link row, the title line carries the date.
    private var textStack: UIStackView!
    private var titleLine: UIStackView!
    /// The date over the unread badge.
    private var tailStack: UIStackView!
    /// The built-in row's four edge constraints. A whole-row slot is pinned to the same edges, so
    /// leaving these active makes two equalities fight over the cell's height — the hidden row's
    /// labels still hold their text and resist compression at 750.
    private var rowConstraints: [NSLayoutConstraint] = []

    public override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        buildHierarchy()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("not used") }

    private func buildHierarchy() {
        // Leading: the avatar with the status indicator over its bottom-trailing corner.
        let avatarHost = UIView()
        avatarView.translatesAutoresizingMaskIntoConstraints = false
        statusIndicatorView.translatesAutoresizingMaskIntoConstraints = false
        statusIndicatorImageView.translatesAutoresizingMaskIntoConstraints = false
        avatarHost.addSubview(avatarView)
        avatarHost.addSubview(statusIndicatorView)
        statusIndicatorView.addSubview(statusIndicatorImageView)
        leadingBox = SearchSlotBox(avatarHost)

        // Subtitle: the receipt or type glyph, then the text.
        let subtitleRow = UIStackView(arrangedSubviews: [receiptView, messageTypeImageView,
                                                         subtitleLabel])
        subtitleRow.axis = .horizontal
        subtitleRow.spacing = 4
        subtitleRow.alignment = .center
        titleBox = SearchSlotBox(titleLabel)
        subtitleBox = SearchSlotBox(subtitleRow)

        // Tail: the date over the unread badge, 8 pt apart — v5's column.
        tailStack = UIStackView(arrangedSubviews: [dateLabel, badgeLabel])
        tailStack.axis = .vertical
        tailStack.spacing = 8
        tailStack.alignment = .trailing
        tailBox = SearchSlotBox(tailStack)

        // The title line: the title, then — on a text or link row only — the date on its
        // baseline, at least 8 pt away.
        titleLine = UIStackView(arrangedSubviews: [titleBox])
        titleLine.axis = .horizontal
        titleLine.spacing = 8
        titleLine.alignment = .firstBaseline
        textStack = UIStackView(arrangedSubviews: [titleLine, subtitleBox])
        textStack.axis = .vertical
        textStack.spacing = 5
        textStack.alignment = .fill
        row = UIStackView(arrangedSubviews: [leadingBox, attachmentIconView, textStack, tailBox,
                                             thumbnailView])
        row.axis = .horizontal
        row.spacing = 12
        row.alignment = .top
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)

        avatarView.layer.masksToBounds = true
        avatarView.addSubview(initialsLabel)
        initialsLabel.translatesAutoresizingMaskIntoConstraints = false
        // The disc is fixed and the font follows Dynamic Type: shrink rather than spill.
        initialsLabel.textAlignment = .center
        initialsLabel.adjustsFontSizeToFitWidth = true
        initialsLabel.minimumScaleFactor = 0.3
        thumbnailView.layer.cornerRadius = 8
        thumbnailView.layer.masksToBounds = true
        thumbnailView.contentMode = .scaleAspectFill
        thumbnailView.addSubview(extraCountScrim)
        extraCountScrim.translatesAutoresizingMaskIntoConstraints = false
        extraCountScrim.isHidden = true
        extraCountScrim.addSubview(extraCountLabel)
        extraCountLabel.translatesAutoresizingMaskIntoConstraints = false
        extraCountLabel.textAlignment = .center
        thumbnailView.addSubview(playGlyphView)
        playGlyphView.translatesAutoresizingMaskIntoConstraints = false
        playGlyphView.contentMode = .center
        playGlyphView.image = UIImage(systemName: "play.fill",
                                      withConfiguration: UIImage.SymbolConfiguration(pointSize: 20))
        playGlyphView.layer.shadowColor = UIColor.black.cgColor
        playGlyphView.layer.shadowOpacity = 0.35
        playGlyphView.layer.shadowRadius = 4
        playGlyphView.layer.shadowOffset = .zero
        playGlyphView.isHidden = true
        attachmentIconView.isHidden = true
        attachmentIconView.clipsToBounds = true

        for label in [titleLabel, subtitleLabel, dateLabel] {
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 1
        }
        // The title gives way to the date on its line, never the reverse.
        titleBox.setContentHuggingPriority(.defaultLow, for: .horizontal)
        titleBox.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        for glyph in [receiptView, messageTypeImageView, statusIndicatorImageView] {
            glyph.contentMode = .scaleAspectFit
            glyph.isHidden = true
        }
        badgeLabel.textAlignment = .center
        badgeLabel.clipsToBounds = true
        badgeLabel.isHidden = true
        badgeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        statusIndicatorView.isHidden = true
        statusIndicatorView.clipsToBounds = true
        dateLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        dateLabel.setContentHuggingPriority(.required, for: .horizontal)
        tailBox.setContentHuggingPriority(.required, for: .horizontal)

        avatarWidth = avatarView.widthAnchor
            .constraint(equalToConstant: SearchUIKitMetrics.conversationAvatar)
        thumbnailWidth = thumbnailView.widthAnchor.constraint(equalToConstant: 96)
        rowConstraints = [
            row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
        ]
        NSLayoutConstraint.activate(rowConstraints)
        NSLayoutConstraint.activate([
            avatarView.topAnchor.constraint(equalTo: avatarHost.topAnchor),
            avatarView.bottomAnchor.constraint(equalTo: avatarHost.bottomAnchor),
            avatarView.leadingAnchor.constraint(equalTo: avatarHost.leadingAnchor),
            avatarView.trailingAnchor.constraint(equalTo: avatarHost.trailingAnchor),
            avatarWidth,
            avatarView.heightAnchor.constraint(equalTo: avatarView.widthAnchor),
            initialsLabel.centerXAnchor.constraint(equalTo: avatarView.centerXAnchor),
            initialsLabel.centerYAnchor.constraint(equalTo: avatarView.centerYAnchor),
            initialsLabel.widthAnchor.constraint(lessThanOrEqualTo: avatarView.widthAnchor),
            // v5 §3.2 pins the indicator to the avatar's trailing −1 / bottom.
            statusIndicatorView.trailingAnchor.constraint(equalTo: avatarView.trailingAnchor,
                                                          constant: 1),
            statusIndicatorView.bottomAnchor.constraint(equalTo: avatarView.bottomAnchor),
            statusIndicatorView.widthAnchor.constraint(equalToConstant: Metrics.statusIndicator),
            statusIndicatorView.heightAnchor.constraint(equalToConstant: Metrics.statusIndicator),
            statusIndicatorImageView.centerXAnchor
                .constraint(equalTo: statusIndicatorView.centerXAnchor),
            statusIndicatorImageView.centerYAnchor
                .constraint(equalTo: statusIndicatorView.centerYAnchor),
            statusIndicatorImageView.widthAnchor
                .constraint(equalToConstant: Metrics.statusIndicator * 0.6),
            statusIndicatorImageView.heightAnchor
                .constraint(equalToConstant: Metrics.statusIndicator * 0.6),
            receiptView.widthAnchor.constraint(equalToConstant: 16),
            receiptView.heightAnchor.constraint(equalToConstant: 16),
            messageTypeImageView.widthAnchor.constraint(equalToConstant: 16),
            messageTypeImageView.heightAnchor.constraint(equalToConstant: 16),
            thumbnailWidth,
            thumbnailView.heightAnchor.constraint(equalToConstant: 64),
            extraCountScrim.topAnchor.constraint(equalTo: thumbnailView.topAnchor),
            extraCountScrim.bottomAnchor.constraint(equalTo: thumbnailView.bottomAnchor),
            extraCountScrim.leadingAnchor.constraint(equalTo: thumbnailView.leadingAnchor),
            extraCountScrim.trailingAnchor.constraint(equalTo: thumbnailView.trailingAnchor),
            extraCountLabel.centerXAnchor.constraint(equalTo: extraCountScrim.centerXAnchor),
            extraCountLabel.centerYAnchor.constraint(equalTo: extraCountScrim.centerYAnchor),
            playGlyphView.centerXAnchor.constraint(equalTo: thumbnailView.centerXAnchor),
            playGlyphView.centerYAnchor.constraint(equalTo: thumbnailView.centerYAnchor),
            attachmentIconView.widthAnchor.constraint(equalToConstant: 40),
            attachmentIconView.heightAnchor.constraint(equalToConstant: 40),
        ])
    }

    enum Metrics {
        /// v5 §3.2's indicator, which is **14**, not the Conversations row's 12.
        static let statusIndicator: CGFloat = 14
        /// The online dot's ring, 2 pt as the SwiftUI toolkit's `CometChatStatusIndicator` draws
        /// it; a group's disc keeps a 1 pt ring, as its `CometChatGroupTypeBadge` does.
        static let onlineRing: CGFloat = 2
        static let groupRing: CGFloat = 1
        /// The least gap between a row's text and what trails it: 12 + the SwiftUI row's
        /// `Spacer(minLength: 8)` + 12.
        static let textToTrailing: CGFloat = 32
    }

    /// The four faces of the one row class, each laid out as its SwiftUI row is.
    enum Kind {
        /// Avatar · title over subtitle · date over badge, top-aligned.
        case conversation
        /// Title and date on one baseline, the subtitle full width beneath — no avatar.
        case message
        /// Title over subtitle · the 96 × 64 thumbnail, centred, no date.
        case media
        /// The 40 pt icon · title over subtitle · date, centred.
        case attachment
    }

    private func arrange(_ kind: Kind) {
        leadingBox.isHidden = kind != .conversation
        attachmentIconView.isHidden = kind != .attachment
        thumbnailView.isHidden = kind != .media
        tailBox.isHidden = kind == .message || kind == .media
        badgeLabel.isHidden = kind != .conversation || badgeLabel.isHidden
        row.alignment = kind == .conversation ? .top : .center
        row.setCustomSpacing(kind == .message ? 12 : Metrics.textToTrailing, after: textStack)
        textStack.spacing = switch kind {
        case .conversation: 5
        case .message, .media: 4
        case .attachment: 2
        }
        let dateOnTitleLine = kind == .message
        if dateOnTitleLine, dateLabel.superview !== titleLine {
            tailStack.removeArrangedSubview(dateLabel)
            titleLine.addArrangedSubview(dateLabel)
        } else if !dateOnTitleLine, dateLabel.superview !== tailStack {
            titleLine.removeArrangedSubview(dateLabel)
            tailStack.insertArrangedSubview(dateLabel, at: 0)
        }
        dateLabel.isHidden = kind == .media
        extraCountScrim.isHidden = true
        playGlyphView.isHidden = true
    }

    open override func prepareForReuse() {
        super.prepareForReuse()
        installedSlots.forEach { $0.removeFromSuperview() }
        installedSlots = []
        installedBoxes.forEach { $0.reset() }
        installedBoxes = []
        row.isHidden = false
        NSLayoutConstraint.activate(rowConstraints)
        avatarView.image = nil
        thumbnailView.image = nil
        thumbnailURL = nil
        extraCountLabel.text = nil
        extraCountScrim.isHidden = true
        playGlyphView.isHidden = true
        attachmentIconView.image = nil
        attachmentIconView.isHidden = true
        thumbnailView.isHidden = true
        titleLabel.attributedText = nil
        subtitleLabel.attributedText = nil
        receiptView.isHidden = true
        messageTypeImageView.isHidden = true
        statusIndicatorView.isHidden = true
        statusIndicatorImageView.isHidden = true
        badgeLabel.isHidden = true
        // The title/subtitle stack stops being one element when a slot is installed, as SwiftUI's
        // `.combine` does; reuse must put that back.
        isAccessibilityElement = true
    }

    // MARK: - Configure

    /// The whole conversation row, from the value type — so the decorations (the presence dot,
    /// the receipt, the type glyph, the unread badge) cannot be forgotten at a call site the way
    /// a pile of primitives can.
    open func configure(with conversation: ChatConversation, keyword: String,
                        dateText: String, hideUserStatus: Bool, hideGroupType: Bool,
                        privateGroupIcon: UIImage? = nil, protectedGroupIcon: UIImage? = nil,
                        style: SearchStyle, theme: CometChatUIKitTheme) {
        let preview = conversation.lastMessage
        configureConversation(
            title: conversation.title,
            // A conversation with **no last message draws no subtitle** (register S14), and its
            // date and badge still come from `updatedAt` and `unreadCount` — as v5 does.
            subtitle: preview.map { p in
                p.senderPrefix.map { CometChatStrings.senderPrefix($0) + p.text } ?? p.text
            },
            date: dateText, unreadCount: conversation.unreadCount, keyword: keyword,
            style: style, theme: theme)

        // The receipt wins over the type glyph, and the two are never both drawn.
        let receipt = conversation.receipt
        let showsReceipt = preview != nil
            && RowRules.showsReceipt(receipt: receipt, unreadCount: conversation.unreadCount,
                                     hideReceipts: false)
        receiptView.isHidden = !showsReceipt
        // v5's receipt art and tints (`ReceiptState.art`, `receiptTint`), as the SwiftUI row and
        // the conversation row draw them — an SF Symbol here was the same drift (bug bash 1, #14).
        receiptView.image = showsReceipt ? receipt.map { $0.art.uiImage } : nil
        receiptView.tintColor = receipt.map { theme.receiptTint($0) } ?? theme.iconTintSecondary
        if let glyph = preview?.messageType, !showsReceipt {
            messageTypeImageView.isHidden = false
            messageTypeImageView.image = UIImage(systemName: glyph.symbolName)
            messageTypeImageView.tintColor = style.messageTypeImageTint ?? theme.iconTintSecondary
        } else {
            messageTypeImageView.isHidden = true
        }

        applyStatusIndicator(conversation, hideUserStatus: hideUserStatus,
                             hideGroupType: hideGroupType, privateGroupIcon: privateGroupIcon,
                             protectedGroupIcon: protectedGroupIcon, style: style, theme: theme)
    }

    /// Android's rule, read from Core so the two toolkits cannot disagree: `hideUserStatus` reads
    /// as "offline" and `hideGroupType` as "a public group", and a public group shows nothing.
    private func applyStatusIndicator(_ conversation: ChatConversation,
                                      hideUserStatus: Bool, hideGroupType: Bool,
                                      privateGroupIcon: UIImage?, protectedGroupIcon: UIImage?,
                                      style: SearchStyle, theme: CometChatUIKitTheme) {
        statusIndicatorView.layer.cornerRadius = Metrics.statusIndicator / 2
        statusIndicatorView.layer.borderWidth = Metrics.groupRing
        statusIndicatorView.layer.borderColor = (style.backgroundColor ?? theme.background1).cgColor
        switch RowRules.statusIndicator(for: conversation, hideUserStatus: hideUserStatus,
                                        hideGroupType: hideGroupType) {
        case .none:
            statusIndicatorView.isHidden = true
            statusIndicatorImageView.isHidden = true
        case .online:
            statusIndicatorView.isHidden = false
            statusIndicatorView.backgroundColor = theme.success
            statusIndicatorView.layer.borderWidth = Metrics.onlineRing
            statusIndicatorImageView.isHidden = true
        case .privateGroup:
            statusIndicatorView.isHidden = false
            statusIndicatorView.backgroundColor = theme.success
            statusIndicatorImageView.isHidden = false
            statusIndicatorImageView.image = privateGroupIcon
                ?? UIImage(systemName: "shield.fill")
            // v5's `privateGroupImageTintColor` / `passwordGroupImageTintColor`,
            // `backgroundColor01` — the page colour, as the SwiftUI row tints it.
            statusIndicatorImageView.tintColor = style.backgroundColor ?? theme.background1
        case .protectedGroup:
            statusIndicatorView.isHidden = false
            statusIndicatorView.backgroundColor = theme.warning
            statusIndicatorImageView.isHidden = false
            statusIndicatorImageView.image = protectedGroupIcon
                ?? UIImage(systemName: "lock.fill")
            // v5's `privateGroupImageTintColor` / `passwordGroupImageTintColor`,
            // `backgroundColor01` — the page colour, as the SwiftUI row tints it.
            statusIndicatorImageView.tintColor = style.backgroundColor ?? theme.background1
        }
    }

    @objc public func configureConversation(title: String, subtitle: String?, date: String,
                                            unreadCount: Int, keyword: String,
                                            style: SearchStyle, theme: CometChatUIKitTheme) {
        avatarWidth.constant = SearchUIKitMetrics.conversationAvatar
        arrange(.conversation)
        avatarView.layer.cornerRadius = SearchUIKitMetrics.conversationAvatar / 2
        // v5's search row takes the default `AvatarStyle` (`CometChatSearch.swift:53`), and the
        // same two-letter initials every other avatar draws (the SwiftUI row's `CometChatAvatar`).
        avatarView.backgroundColor = theme.avatarFallbackBackground
        initialsLabel.text = CometChatConversationListItem.initials(for: title)
        initialsLabel.textColor = theme.avatarFallbackText
        initialsLabel.font = theme.heading2Bold

        titleLabel.attributedText = Self.highlighted(
            title, keyword: keyword,
            font: style.listItemTitleFont ?? theme.heading4Medium,
            color: style.listItemTitleTextColor ?? theme.textPrimary,
            highlight: style.highlightTextColor ?? theme.textHighlight)
        subtitleLabel.attributedText = subtitle.map {
            Self.highlighted($0, keyword: keyword,
                             font: style.listItemSubTitleFont ?? theme.bodyRegular,
                             color: style.listItemSubTitleTextColor ?? theme.textSecondary,
                             highlight: style.highlightTextColor ?? theme.textHighlight)
        }
        subtitleBox.isHidden = subtitle == nil
        dateLabel.text = date
        dateLabel.font = style.conversationTimestampTextFont ?? theme.caption1Regular
        dateLabel.textColor = style.conversationDateTextColor ?? theme.textSecondary

        // The Kotlin View toolkit's threshold (`CometChatBadgeCount.kt:242-255`): 999 and above
        // read as the localised cap, so 999 itself already reads "999+". Compose caps at 1000 and
        // Android v6 at 99 — the XML toolkit wins on both iOS toolkits.
        badgeLabel.isHidden = unreadCount == 0
        badgeLabel.text = unreadCount < 999 ? "\(unreadCount)"
                                            : CometChatStrings.unreadMessageCountMax
        badgeLabel.font = style.badgeFont ?? theme.caption1Medium
        badgeLabel.textColor = style.badgeTextColor ?? theme.textWhite
        badgeLabel.backgroundColor = style.badgeBackgroundColor ?? theme.primary

        contentView.backgroundColor = style.listItemBackground
        accessibilityLabel = [title, subtitle, date].compactMap { $0 }.joined(separator: ", ")
    }

    @objc public func configureMessage(title: String, subtitle: String, date: String,
                                       keyword: String, isLink: Bool,
                                       style: SearchStyle, theme: CometChatUIKitTheme) {
        configureMessage(title: title, formattedSubtitle: AttributedString(subtitle), date: date,
                         keyword: keyword, isLink: isLink, style: style, theme: theme)
    }

    /// The message row over the mapper's **marked** subtitle (``SearchRowText/subtitle``, the
    /// sender prefix already in front) — the screen's path. The `String` overload is the same
    /// row over text with no marks.
    func configureMessage(title: String, formattedSubtitle subtitle: AttributedString,
                          date: String, keyword: String, isLink: Bool,
                          style: SearchStyle, theme: CometChatUIKitTheme) {
        // **No avatar**: the row's text starts at x = 16, which is what tells the two sections
        // apart at a glance.
        avatarWidth.constant = 0
        badgeLabel.isHidden = true
        arrange(.message)
        subtitleBox.isHidden = false
        titleLabel.attributedText = Self.highlighted(
            title, keyword: keyword,
            font: style.messageTitleTextFont ?? style.listItemTitleFont ?? theme.heading4Medium,
            // SECONDARY, per row. v5 arrived here by mutating the view controller's shared title
            // colour when it built a text row, which left every later conversation title grey
            // (register S22).
            color: style.messageTitleTextColor ?? theme.textSecondary,
            highlight: style.highlightTextColor ?? theme.textHighlight)
        subtitleLabel.attributedText = Self.highlighted(
            subtitle, keyword: keyword,
            font: style.messageSubtitleTextFont ?? style.listItemSubTitleFont ?? theme.bodyRegular,
            color: isLink ? (style.messageLinkTextColor ?? theme.textHighlight)
                          : (style.messageSubtitleTextColor ?? theme.textPrimary),
            highlight: style.highlightTextColor ?? theme.textHighlight,
            linkColor: style.messageLinkTextColor ?? theme.textHighlight, theme: theme)
        // D8 — the link's target is plain text. The label must NOT become interactive: an
        // always-interactive label is an accessibility element the height of its text and fails
        // the hit-area audit for nothing.
        subtitleLabel.isUserInteractionEnabled = false
        dateLabel.text = date
        dateLabel.font = style.messageDateTextFont ?? theme.caption1Regular
        dateLabel.textColor = style.messageDateTextColor ?? theme.textSecondary
        contentView.backgroundColor = style.messageItemBackgroundColor
        accessibilityLabel = "\(title), \(String(subtitle.characters)), \(date)"
    }

    @objc public func configureMedia(title: String, subtitle: String, date: String,
                                     extraCount: Int, keyword: String,
                                     style: SearchStyle, theme: CometChatUIKitTheme) {
        configureMedia(title: title, subtitle: subtitle, date: date, extraCount: extraCount,
                       keyword: keyword, thumbnailURL: nil, isVideo: false, style: style, theme: theme)
    }

    /// The media row with its thumbnail: an image through the Kit's cached loader, a video's
    /// first frame through the poster loader — v5 used `AVAssetImageGenerator`, Android lets
    /// Glide decode the video. The first version never loaded anything into `thumbnailView`.
    @objc public func configureMedia(title: String, subtitle: String, date: String,
                                     extraCount: Int, keyword: String,
                                     thumbnailURL: URL?, isVideo: Bool,
                                     style: SearchStyle, theme: CometChatUIKitTheme) {
        configureMedia(title: title, formattedSubtitle: AttributedString(subtitle), date: date,
                       extraCount: extraCount, keyword: keyword, thumbnailURL: thumbnailURL,
                       isVideo: isVideo, style: style, theme: theme)
    }

    /// The media row over the mapper's marked subtitle — the screen's path.
    func configureMedia(title: String, formattedSubtitle subtitle: AttributedString,
                        date: String, extraCount: Int, keyword: String,
                        thumbnailURL: URL?, isVideo: Bool,
                        style: SearchStyle, theme: CometChatUIKitTheme) {
        configureMessage(title: title, formattedSubtitle: subtitle, date: date, keyword: keyword,
                         isLink: false, style: style, theme: theme)
        // The SwiftUI media row: no date, the subtitle in the subtitle colour, never a link's.
        arrange(.media)
        subtitleLabel.attributedText = Self.highlighted(
            subtitle, keyword: keyword,
            font: style.messageSubtitleTextFont ?? style.listItemSubTitleFont ?? theme.bodyRegular,
            color: style.messageSubtitleTextColor ?? theme.textPrimary,
            highlight: style.highlightTextColor ?? theme.textHighlight,
            linkColor: style.messageLinkTextColor ?? theme.textHighlight, theme: theme)
        thumbnailView.backgroundColor = theme.background3
        loadThumbnail(thumbnailURL, isVideo: isVideo)
        // The count over its scrim, or a single video's play glyph — alternatives, as v5 has
        // them.
        if extraCount > 0 {
            extraCountScrim.isHidden = false
            extraCountScrim.backgroundColor = style.mediaExtraCountScrimColor
                ?? UIColor.black.withAlphaComponent(0.45)
            extraCountLabel.text = "+\(extraCount)"
            extraCountLabel.textColor = theme.textWhite
            extraCountLabel.font = theme.heading4Medium
        } else if isVideo {
            playGlyphView.isHidden = false
            playGlyphView.tintColor = theme.textWhite
        }
        accessibilityLabel = "\(title), \(String(subtitle.characters))"
    }

    /// An audio or document hit, as the SwiftUI toolkit's attachment row draws it: a 40 pt
    /// icon — audio a primary disc with a play glyph, a document its file-type art — then a
    /// semibold title over a caption, and the date.
    @objc public func configureAttachment(title: String, subtitle: String, date: String,
                                          keyword: String, isAudio: Bool, mimeType: String?,
                                          fileName: String?,
                                          style: SearchStyle,
                                          theme: CometChatUIKitTheme) {
        configureAttachment(title: title, formattedSubtitle: AttributedString(subtitle),
                            date: date, keyword: keyword, isAudio: isAudio, mimeType: mimeType,
                            fileName: fileName, style: style, theme: theme)
    }

    /// The attachment row over the mapper's marked subtitle — the screen's path.
    func configureAttachment(title: String, formattedSubtitle subtitle: AttributedString,
                             date: String, keyword: String, isAudio: Bool, mimeType: String?,
                             fileName: String?, style: SearchStyle,
                             theme: CometChatUIKitTheme) {
        avatarWidth.constant = 0
        badgeLabel.isHidden = true
        arrange(.attachment)
        subtitleBox.isHidden = false
        if isAudio {
            // No alignment insets: a symbol's would make Auto Layout size the inset rect, and
            // the 40 pt disc came out 36.5 tall.
            attachmentIconView.image = UIImage(
                systemName: "play.fill",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 15))?
                .withAlignmentRectInsets(.zero)
            attachmentIconView.contentMode = .center
            attachmentIconView.tintColor = theme.textWhite
            attachmentIconView.backgroundColor = style.attachmentIconBackgroundColor ?? theme.primary
            attachmentIconView.layer.cornerRadius = 20
        } else {
            attachmentIconView.image = ComposerFileType(mimeType: mimeType, name: fileName)
                .asset.uiImage
            attachmentIconView.contentMode = .scaleAspectFit
            attachmentIconView.backgroundColor = .clear
            attachmentIconView.layer.cornerRadius = 0
        }
        let highlight = style.highlightTextColor ?? theme.textHighlight
        titleLabel.attributedText = Self.highlighted(
            title, keyword: keyword, font: theme.bodyBold,
            color: style.messageTitleTextColor ?? theme.textSecondary, highlight: highlight)
        subtitleLabel.attributedText = Self.highlighted(
            subtitle, keyword: keyword, font: theme.caption1Regular,
            color: style.messageSubtitleTextColor ?? theme.textPrimary, highlight: highlight,
            linkColor: style.messageLinkTextColor ?? theme.textHighlight, theme: theme)
        subtitleLabel.isUserInteractionEnabled = false
        dateLabel.text = date
        dateLabel.font = style.messageDateTextFont ?? theme.caption1Regular
        dateLabel.textColor = style.messageDateTextColor ?? theme.textSecondary
        contentView.backgroundColor = style.messageItemBackgroundColor
        accessibilityLabel = "\(title), \(String(subtitle.characters)), \(date)"
    }

    /// The URL the thumbnail on screen belongs to — a load that lands after reuse is dropped.
    private var thumbnailURL: URL?

    private func loadThumbnail(_ url: URL?, isVideo: Bool) {
        thumbnailURL = url
        guard let url else { return }
        Task { @MainActor [weak self] in
            let image = isVideo
                ? await VideoPosterLoader.shared.poster(for: url)
                : await CometChatImageLoader.shared.image(for: url)
            guard let self, self.thumbnailURL == url else { return }
            self.thumbnailView.image = image
        }
    }

    // MARK: - Slots

    /// A slot view replacing part of the row.
    ///
    /// Installing one stops the cell being a single accessibility element, as SwiftUI's
    /// `.combine` does — a title stack that stayed one element swallowed a custom slot view and
    /// XCUI could not find it.
    @objc public func install(_ view: UIView, in container: UIView) {
        if let box = container as? SearchSlotBox {
            box.install(view)
            installedBoxes.append(box)
        } else {
            view.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(view)
            NSLayoutConstraint.activate([
                view.topAnchor.constraint(equalTo: container.topAnchor),
                view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                view.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            ])
        }
        installedSlots.append(view)
        isAccessibilityElement = false
    }

    /// The whole row replaced. After this the four section slots are **not consulted**, as
    /// Android has it (`KV` `ConvVH:233`) — so the built-in row is taken down rather than left
    /// to draw underneath.
    @objc public func install(wholeRow view: UIView) {
        row.isHidden = true
        NSLayoutConstraint.deactivate(rowConstraints)
        install(view, in: contentView)
    }

    // MARK: - Highlighting

    /// **One implementation**, not v5's two — case-insensitive, every occurrence, bold plus the
    /// highlight colour, titles and subtitles. v5's subtitle one was gated on a static the Kit
    /// never wrote and never ran in a shipped app (register S23).
    /// The same, over the mapper's **marked** text (ENG-40701 / ENG-40702): Core's marks drawn as
    /// the message bubble draws them — bold and italic as the font's traits, inline code
    /// monospaced, underline and strikethrough as lines, a mention in v5's conversation-list
    /// mention colours (`primary`, the logged-in user's in `warning`, each over its 20 % tint) —
    /// except that a markdown link is the link colour and nothing more: no `.link` attribute and
    /// no underline, because the row's only destination is the message (plan §7 D8). The keyword
    /// highlight is laid over the result.
    static func highlighted(_ text: AttributedString, keyword: String, font: UIFont,
                            color: UIColor, highlight: UIColor, linkColor: UIColor,
                            theme: CometChatUIKitTheme) -> NSAttributedString {
        let plain = String(text.characters)
        let result = NSMutableAttributedString(attributedString: highlighted(
            plain, keyword: "", font: font, color: color, highlight: highlight))
        var offset = 0
        for run in text.runs {
            let length = String(text[run.range].characters).utf16.count
            let range = NSRange(location: offset, length: length)
            offset += length
            if let formats = run[RichTextFormatsAttribute.self], !formats.isEmpty {
                var runFont = formats.contains(.inlineCode)
                    ? UIFont.monospacedSystemFont(ofSize: font.pointSize, weight: .regular) : font
                if formats.contains(.bold) { runFont = runFont.cometChatAdding(.traitBold) }
                if formats.contains(.italic) { runFont = runFont.cometChatAdding(.traitItalic) }
                result.addAttribute(.font, value: runFont, range: range)
                if formats.contains(.underline) {
                    result.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue,
                                        range: range)
                }
                if formats.contains(.strikethrough) {
                    result.addAttribute(.strikethroughStyle,
                                        value: NSUnderlineStyle.single.rawValue, range: range)
                }
                if formats.contains(.link) {
                    result.addAttribute(.foregroundColor, value: linkColor, range: range)
                }
            }
            if run[CometChatMentionAttribute.self] != nil {
                let tint = run[CometChatSelfMentionAttribute.self] == true
                    ? theme.warning : theme.primary
                result.addAttribute(.foregroundColor, value: tint, range: range)
                result.addAttribute(.backgroundColor, value: tint.withAlphaComponent(0.2),
                                    range: range)
            }
        }
        paintKeyword(keyword, in: result, size: font.pointSize, highlight: highlight)
        return result
    }

    @objc public static func highlighted(_ text: String, keyword: String, font: UIFont,
                                         color: UIColor,
                                         highlight: UIColor) -> NSAttributedString {
        // Truncating at the tail, as SwiftUI's `lineLimit(1)` does: an attributed string carries
        // its own paragraph style and drops the label's `lineBreakMode`, so a subtitle with a
        // second line was cut at the line break with no "…".
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        let result = NSMutableAttributedString(
            string: text,
            attributes: [.font: font, .foregroundColor: color, .paragraphStyle: paragraph])
        paintKeyword(keyword, in: result, size: font.pointSize, highlight: highlight)
        return result
    }

    /// Every case-insensitive occurrence of `keyword` bold and in the highlight colour.
    private static func paintKeyword(_ keyword: String, in result: NSMutableAttributedString,
                                     size: CGFloat, highlight: UIColor) {
        let keyword = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return }
        let text = result.string as NSString
        let bold = UIFont.boldSystemFont(ofSize: size)
        var searchRange = NSRange(location: 0, length: text.length)
        while searchRange.location < text.length {
            let found = text.range(of: keyword, options: [.caseInsensitive], range: searchRange)
            guard found.location != NSNotFound else { break }
            result.addAttributes([.font: bold, .foregroundColor: highlight], range: found)
            let next = found.location + max(found.length, 1)
            searchRange = NSRange(location: next, length: max(0, text.length - next))
        }
    }
}
