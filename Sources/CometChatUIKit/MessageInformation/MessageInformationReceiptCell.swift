import UIKit
import CometChatSDK
import CometChatCore

/// One receipt row, as a real `UITableViewCell` — v5's `CometChatListItem` as message information
/// fills it (`CometChatMessageInformation.swift:246-374` on master-v5), behaviour Android's
/// (`MessageInformationAdapter.kt:132-197`; Kotlin's one-to-one block, `CometChatMessageInformation.kt:408-438`).
///
/// Two faces through one identifier:
/// - **group** (``configure(receipt:message:style:receiptStyle:dateText:)``): a 40 pt avatar, the
///   name, then "Read" **iff** read and "Delivered" **iff** delivered, each with its own date in the
///   trailing column under the name — the name alone with neither (MI21); a sender-less receipt is
///   a blank row (MI15).
/// - **one-to-one** (``configureUserRow(kind:date:style:receiptStyle:dateText:)``): no avatar, the
///   title `[tick] Read` with v5's 16 × 16 attachment, the date below — or no date line (MI9).
///
/// `open`, replaceable through ``CometChatMessageInformation/listItemCellClass``. Everything a
/// configure call sets is undone in ``prepareForReuse()``.
@objc(MessageInformationReceiptCell)
open class MessageInformationReceiptCell: UITableViewCell {

    @objc public static let reuseIdentifier = "MessageInformationReceiptCell"

    /// Initials, shown until (or unless) an image loads.
    public let avatarView = UILabel()
    /// The avatar image, layered over the initials.
    public let avatarImageView = UIImageView()
    /// The name, or the attributed `[tick] Read`.
    public let titleLabel = UILabel()
    /// "Read" / "Delivered" (group), or the date (one-to-one) — 5 pt under the title.
    public let subtitleStack = UIStackView()
    /// The transparent spacer at the title's font, then one date per line — so the dates sit beside
    /// their lines, under the name (v5 `:331-337`).
    public let tailStack = UIStackView()
    /// `setListItemView`'s view; cleared on reuse.
    public private(set) var slotView: UIView?
    /// The theme the row resolves unset values against.
    @objc public var theme = CometChatUIKitTheme.shared
    /// The avatar's look; unset values follow the theme.
    @objc public var avatarStyle = AvatarStyle()

    let avatarContainer = UIView()
    let textStack = UIStackView()
    let rowStack = UIStackView()
    private var imageTask: Task<Void, Never>?

    public override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    /// **Override point** — v5's geometry: margins 12 / 16, avatar 40, avatar → text 12,
    /// title → subtitle 5, the tail ≥ 8 after the text.
    open func setupViews() {
        selectionStyle = .none
        backgroundColor = .clear

        avatarView.textAlignment = .center
        avatarView.clipsToBounds = true
        avatarView.layer.cornerRadius = 20
        avatarView.adjustsFontSizeToFitWidth = true
        avatarView.minimumScaleFactor = 0.3
        avatarView.isAccessibilityElement = false
        avatarImageView.clipsToBounds = true
        avatarImageView.layer.cornerRadius = 20
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.isHidden = true
        for v in [avatarView, avatarImageView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            avatarContainer.addSubview(v)
            NSLayoutConstraint.activate([
                v.leadingAnchor.constraint(equalTo: avatarContainer.leadingAnchor),
                v.trailingAnchor.constraint(equalTo: avatarContainer.trailingAnchor),
                v.topAnchor.constraint(equalTo: avatarContainer.topAnchor),
                v.bottomAnchor.constraint(equalTo: avatarContainer.bottomAnchor),
            ])
        }
        avatarContainer.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            avatarContainer.widthAnchor.constraint(equalToConstant: MessageInformationMetrics.avatarSize),
            avatarContainer.heightAnchor.constraint(equalToConstant: MessageInformationMetrics.avatarSize),
        ])

        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontForContentSizeCategory = true
        subtitleStack.axis = .vertical
        subtitleStack.alignment = .leading
        textStack.axis = .vertical
        textStack.alignment = .fill
        textStack.spacing = MessageInformationMetrics.titleGap
        textStack.addArrangedSubview(titleLabel)
        textStack.addArrangedSubview(subtitleStack)
        tailStack.axis = .vertical
        tailStack.alignment = .leading
        tailStack.setContentHuggingPriority(.required, for: .horizontal)
        tailStack.setContentCompressionResistancePriority(.required, for: .horizontal)

        rowStack.axis = .horizontal
        rowStack.alignment = .top
        rowStack.spacing = MessageInformationMetrics.avatarGap
        rowStack.translatesAutoresizingMaskIntoConstraints = false
        rowStack.addArrangedSubview(avatarContainer)
        rowStack.addArrangedSubview(textStack)
        rowStack.addArrangedSubview(tailStack)
        rowStack.setCustomSpacing(8, after: textStack)
        contentView.addSubview(rowStack)
        NSLayoutConstraint.activate([
            rowStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: MessageInformationMetrics.rowVertical),
            rowStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -MessageInformationMetrics.rowVertical),
            rowStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: MessageInformationMetrics.rowHorizontal),
            rowStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -MessageInformationMetrics.rowHorizontal),
        ])
        isAccessibilityElement = true
    }

    // MARK: - Configuration

    /// A group member's row.
    open func configure(receipt: ChatReceipt, message: BaseMessage, style: MessageInformationStyle,
                        receiptStyle: ReceiptStyle, dateText: (Date) -> String) {
        applyRowChrome(style)
        avatarContainer.isHidden = false
        let name = receipt.sender?.name ?? ""
        avatarView.text = receipt.sender == nil ? "" : CometChatGroupListItem.initials(for: name)
        avatarView.backgroundColor = receipt.sender == nil ? .clear
            : (avatarStyle.backgroundColor ?? theme.avatarFallbackBackground)
        avatarView.textColor = avatarStyle.textColor ?? theme.avatarFallbackText
        avatarView.font = avatarStyle.textFont ?? theme.heading2Bold
        loadAvatar(receipt.sender?.avatarURL)

        titleLabel.attributedText = nil
        titleLabel.text = name
        titleLabel.font = style.listItemTitleFont ?? theme.heading4Medium
        titleLabel.textColor = style.listItemTitleTextColor ?? theme.textPrimary
        titleLabel.accessibilityIdentifier = "cometchat.messageInformation.row.\(receipt.senderUID).title"

        clearStacks()
        var lines: [(kind: String, label: String, date: String)] = []
        if let read = receipt.readAt { lines.append(("read", CometChatStrings.read, dateText(read))) }
        if let delivered = receipt.deliveredAt { lines.append(("delivered", CometChatStrings.delivered, dateText(delivered))) }
        if !lines.isEmpty {
            // The spacer lines the dates up under the name (v5 `:331-337`).
            let spacer = makeLabel(" ", font: titleLabel.font, color: .clear)
            spacer.alpha = 0
            tailStack.addArrangedSubview(spacer)
            tailStack.setCustomSpacing(MessageInformationMetrics.titleGap, after: spacer)
        }
        for line in lines {
            let label = makeLabel(line.label, font: subtitleFont(style), color: subtitleColor(style))
            label.accessibilityIdentifier = "cometchat.messageInformation.row.\(receipt.senderUID).\(line.kind)"
            subtitleStack.addArrangedSubview(label)
            let date = makeLabel(line.date, font: subtitleFont(style), color: subtitleColor(style))
            date.accessibilityIdentifier = "cometchat.messageInformation.row.\(receipt.senderUID).\(line.kind).date"
            tailStack.addArrangedSubview(date)
        }
        tailStack.isHidden = lines.isEmpty

        accessibilityLabel = name
        accessibilityValue = lines.map { "\($0.label) \($0.date)" }.joined(separator: ", ")
        accessibilityIdentifier = "cometchat.messageInformation.row.\(receipt.senderUID)"
    }

    /// A one-to-one row: `[tick] Read` (or Delivered) over its date, or no date line.
    open func configureUserRow(kind: ReceiptState, date: Date?, style: MessageInformationStyle,
                               receiptStyle: ReceiptStyle, dateText: (Date) -> String) {
        applyRowChrome(style)
        avatarContainer.isHidden = true
        imageTask?.cancel()
        let isRead = kind == .read
        let label = isRead ? CometChatStrings.read : CometChatStrings.delivered
        let image = isRead ? receiptStyle.readImage : receiptStyle.deliveredImage
        let tint = isRead ? (receiptStyle.readImageTintColor ?? theme.info)
            : (receiptStyle.deliveredImageTintColor ?? theme.iconTintSecondary)
        let font = style.listItemTitleFont ?? theme.heading4Medium
        let attachment = NSTextAttachment()
        attachment.image = image.withTintColor(tint, renderingMode: .alwaysOriginal)
        attachment.bounds = CGRect(x: 0, y: -2.3, width: MessageInformationMetrics.tickSize,
                                   height: MessageInformationMetrics.tickSize)
        let title = NSMutableAttributedString(attachment: attachment)
        title.append(NSAttributedString(string: " " + label))
        title.addAttributes([.font: font, .foregroundColor: style.listItemTitleTextColor ?? theme.textPrimary],
                            range: NSRange(location: 0, length: title.length))
        titleLabel.text = nil
        titleLabel.attributedText = title
        titleLabel.accessibilityIdentifier = "cometchat.messageInformation.row.\(isRead ? "read" : "delivered").title"

        clearStacks()
        tailStack.isHidden = true
        let dateString = date.map(dateText)
        if let dateString {
            let dateLabel = makeLabel(dateString, font: subtitleFont(style), color: subtitleColor(style))
            dateLabel.accessibilityIdentifier = "cometchat.messageInformation.row.\(isRead ? "read" : "delivered").date"
            subtitleStack.addArrangedSubview(dateLabel)
        }
        accessibilityLabel = CometChatStrings.receiptAccessibilityLabel(kind)
        accessibilityValue = dateString ?? ""
        accessibilityIdentifier = "cometchat.messageInformation.row.\(isRead ? "read" : "delivered")"
    }

    /// Installs `setListItemView`'s view in place of the row's content; the row stops being one
    /// accessibility element so the view's own elements are reachable (traps.md).
    open func set(listItemView: UIView) {
        slotView?.removeFromSuperview()
        rowStack.isHidden = true
        listItemView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(listItemView)
        NSLayoutConstraint.activate([
            listItemView.topAnchor.constraint(equalTo: contentView.topAnchor),
            listItemView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            listItemView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            listItemView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
        ])
        slotView = listItemView
        isAccessibilityElement = false
    }

    /// Loads through Core's shared cache. **Override point.**
    open func loadAvatar(_ url: URL?) {
        imageTask?.cancel()
        avatarImageView.isHidden = true
        avatarImageView.image = nil
        guard let url else { return }
        imageTask = Task { [weak self] in
            let image = await CometChatImageLoader.shared.image(for: url)
            guard !Task.isCancelled, let self, let image else { return }
            self.avatarImageView.image = image
            self.avatarImageView.isHidden = false
        }
    }

    open override func prepareForReuse() {
        super.prepareForReuse()
        slotView?.removeFromSuperview()
        slotView = nil
        rowStack.isHidden = false
        isAccessibilityElement = true
        imageTask?.cancel()
        imageTask = nil
        avatarImageView.image = nil
        avatarImageView.isHidden = true
        avatarView.text = nil
        avatarContainer.isHidden = false
        titleLabel.attributedText = nil
        titleLabel.text = nil
        clearStacks()
        accessibilityLabel = nil
        accessibilityValue = nil
    }

    // MARK: - Helpers

    private func clearStacks() {
        for stack in [subtitleStack, tailStack] {
            for view in stack.arrangedSubviews {
                stack.removeArrangedSubview(view)
                view.removeFromSuperview()
            }
        }
    }

    private func applyRowChrome(_ style: MessageInformationStyle) {
        contentView.backgroundColor = style.listItemBackground
        contentView.layer.borderWidth = style.listItemBorderWidth
        contentView.layer.borderColor = style.listItemBorderColor?.cgColor
        contentView.layer.cornerRadius = style.listItemCornerRadius
        contentView.clipsToBounds = style.listItemCornerRadius > 0
    }

    private func subtitleFont(_ style: MessageInformationStyle) -> UIFont { style.listItemSubTitleFont ?? theme.bodyRegular }
    private func subtitleColor(_ style: MessageInformationStyle) -> UIColor {
        style.listItemSubTitleTextColor ?? theme.textSecondary
    }

    private func makeLabel(_ text: String, font: UIFont, color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = font
        label.textColor = color
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        return label
    }
}
