import UIKit
import CometChatCore

/// One Saved Messages row, as a real `UITableViewCell` — a sibling of
/// `CometChatConversationListItem`, not a subclass (SM-D13): no status indicator, badge,
/// receipt, typing line, pin or selection image, and v5's 5-pt title gap
/// (savedmessages/CometChatUIKit.md §4).
///
/// v5's metrics: 72 pt, 16 / 12 insets, a 48-pt avatar, 12 to the text, 5 between title and
/// subtitle, the date alone in the trailing column, top-pinned. `open`, and replaceable through
/// the screen's `listItemCellClass`; ``configure(with:style:dateText:textFormatters:)`` is the
/// primary override point.
@objc(CometChatSavedMessageListItem)
@MainActor
open class CometChatSavedMessageListItem: UITableViewCell {

    @objc public static let reuseIdentifier = "CometChatSavedMessageListItem"

    // MARK: - Subviews (public, so a subclass can restyle them)

    /// Initials, shown until (or unless) an image loads.
    public let avatarView = UILabel()
    /// The avatar image, layered over the initials.
    public let avatarImageView = UIImageView()
    public let titleLabel = UILabel()
    public let subtitleLabel = UILabel()
    /// The bold `"<name>: "`.
    public let senderPrefixLabel = UILabel()
    /// The type glyph between the prefix and the text.
    public let messageTypeImageView = UIImageView()
    public let dateLabel = UILabel()

    /// Cancelled on reuse — a late download must not land on a recycled cell (traps.md).
    private var imageTask: Task<Void, Never>?

    /// Prefix, glyph, text — the Conversations cell's order, minus the receipt.
    lazy var subtitleStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [senderPrefixLabel, messageTypeImageView, subtitleLabel])
        s.axis = .horizontal; s.spacing = 4; s.alignment = .center
        return s
    }()

    lazy var textStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [titleLabel, subtitleStack])
        s.axis = .vertical; s.spacing = 5; s.alignment = .leading                 // V5LI :93
        return s
    }()

    enum Metrics {
        static let avatar: CGFloat = 48
        static let glyph: CGFloat = 16
        static let rowHeight: CGFloat = 72
    }

    public override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    /// Override point: change the layout without reimplementing the cell.
    open func setupViews() {
        selectionStyle = .none                                                    // V5SM :352
        backgroundColor = .clear

        avatarView.textAlignment = .center
        avatarView.layer.cornerRadius = Metrics.avatar / 2
        avatarView.clipsToBounds = true
        avatarView.adjustsFontSizeToFitWidth = true
        avatarView.minimumScaleFactor = 0.3
        avatarView.translatesAutoresizingMaskIntoConstraints = false
        avatarImageView.translatesAutoresizingMaskIntoConstraints = false
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.clipsToBounds = true
        avatarImageView.layer.cornerRadius = Metrics.avatar / 2
        avatarImageView.isHidden = true

        [titleLabel, subtitleLabel, dateLabel, senderPrefixLabel].forEach {
            $0.adjustsFontForContentSizeCategory = true
            $0.numberOfLines = 1
        }
        titleLabel.lineBreakMode = .byTruncatingTail
        subtitleLabel.lineBreakMode = .byTruncatingTail
        senderPrefixLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        senderPrefixLabel.isHidden = true
        messageTypeImageView.contentMode = .scaleAspectFit
        messageTypeImageView.setContentHuggingPriority(.required, for: .horizontal)
        messageTypeImageView.setContentCompressionResistancePriority(.required, for: .horizontal)
        messageTypeImageView.isHidden = true
        messageTypeImageView.accessibilityLabel = CometChatStrings.messageTypeIcon
        dateLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        dateLabel.setContentHuggingPriority(.required, for: .horizontal)
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        subtitleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        // Identifiers on the labels — a stack view is not a queryable element (traps.md).
        titleLabel.accessibilityIdentifier = "cometchat.savedMessages.row.title"
        subtitleLabel.accessibilityIdentifier = "cometchat.savedMessages.row.subtitle"
        dateLabel.accessibilityIdentifier = "cometchat.savedMessages.row.date"

        textStack.translatesAutoresizingMaskIntoConstraints = false
        dateLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(avatarView)
        contentView.addSubview(avatarImageView)
        contentView.addSubview(textStack)
        contentView.addSubview(dateLabel)

        NSLayoutConstraint.activate([
            avatarView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            avatarView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            avatarView.widthAnchor.constraint(equalToConstant: Metrics.avatar),
            avatarView.heightAnchor.constraint(equalToConstant: Metrics.avatar),
            avatarImageView.leadingAnchor.constraint(equalTo: avatarView.leadingAnchor),
            avatarImageView.trailingAnchor.constraint(equalTo: avatarView.trailingAnchor),
            avatarImageView.topAnchor.constraint(equalTo: avatarView.topAnchor),
            avatarImageView.bottomAnchor.constraint(equalTo: avatarView.bottomAnchor),

            messageTypeImageView.widthAnchor.constraint(equalToConstant: Metrics.glyph),
            messageTypeImageView.heightAnchor.constraint(equalToConstant: Metrics.glyph),

            textStack.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 12),
            textStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            textStack.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 12),
            textStack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -12),

            // The date alone, top-pinned and right-aligned (v5's tail).
            dateLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            dateLabel.leadingAnchor.constraint(greaterThanOrEqualTo: textStack.trailingAnchor, constant: 8),
            dateLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: Metrics.rowHeight),
        ])
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    // MARK: - Configuration

    /// The primary override point. `dateText` is the controller's (its `dateTimeFormatter`'s
    /// nine buckets apply); `nil` hides the date (`sentAt == 0`). `textFormatters` are the
    /// preview's chain, carried as the Conversations cell carries them.
    open func configure(with item: SavedMessageItem, style: SavedMessagesStyle, dateText: String?,
                        textFormatters: [any CometChatTextFormatter]) {
        let theme = CometChatUIKitTheme.shared
        contentView.backgroundColor = style.listItemBackground ?? .clear
        contentView.layer.borderWidth = style.listItemBorderWidth
        contentView.layer.borderColor = (style.listItemBorderColor ?? theme.strokeLight).cgColor
        contentView.layer.cornerRadius = style.listItemCornerRadius

        titleLabel.text = item.sourceTitle
        titleLabel.textColor = style.listItemTitleTextColor ?? theme.textPrimary
        titleLabel.font = style.listItemTitleFont ?? theme.heading4Medium

        let preview = item.preview
        let subtitleFont = style.listItemSubTitleFont ?? theme.bodyRegular
        let subtitleColor = style.listItemSubTitleTextColor ?? theme.textSecondary
        subtitleLabel.text = preview.text
        subtitleLabel.textColor = subtitleColor
        subtitleLabel.font = preview.isDeleted
            ? UIFont(descriptor: subtitleFont.fontDescriptor.withSymbolicTraits(.traitItalic)
                        ?? subtitleFont.fontDescriptor, size: subtitleFont.pointSize)
            : subtitleFont

        let prefix = preview.senderPrefix ?? ""
        senderPrefixLabel.isHidden = prefix.isEmpty
        senderPrefixLabel.text = prefix.isEmpty ? nil : CometChatStrings.senderPrefix(prefix)
        senderPrefixLabel.textColor = subtitleColor
        senderPrefixLabel.font = UIFont(
            descriptor: subtitleFont.fontDescriptor.withSymbolicTraits(.traitBold) ?? subtitleFont.fontDescriptor,
            size: subtitleFont.pointSize)

        if let glyph = preview.messageType {
            messageTypeImageView.isHidden = false
            messageTypeImageView.image = UIImage(systemName: glyph.symbolName)
            messageTypeImageView.tintColor = style.messageTypeImageTint ?? theme.iconTintSecondary
        } else {
            messageTypeImageView.isHidden = true
            messageTypeImageView.image = nil
        }

        dateLabel.isHidden = dateText == nil
        dateLabel.text = dateText
        dateLabel.textColor = style.dateColor ?? theme.textSecondary
        dateLabel.font = style.dateFont ?? theme.caption1Regular

        avatarView.text = Self.initials(for: item.sourceTitle)
        avatarView.backgroundColor = style.avatarBackgroundColor ?? theme.avatarFallbackBackground
        avatarView.textColor = style.avatarTextColor ?? theme.avatarFallbackText
        avatarView.font = style.avatarTextFont ?? theme.heading2Bold   // v5 `AvatarStyle.textFont`

        accessibilityLabel = item.sourceTitle
        accessibilityValue = [Self.subtitleText(for: item), dateText].compactMap { $0 }.joined(separator: ", ")
        loadAvatar(item.sourceAvatarURL)
    }

    /// Loads through Core's shared cache. **Override point** for an app's own image loader.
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

    /// The preview as one sentence — what a screen reader hears.
    static func subtitleText(for item: SavedMessageItem) -> String {
        let p = item.preview
        guard let prefix = p.senderPrefix, !prefix.isEmpty else { return p.text }
        return CometChatStrings.senderPrefix(prefix) + p.text
    }

    /// The SwiftUI avatar's rule: the first letter of up to two words, "#" when there is none.
    static func initials(for title: String) -> String {
        let letters = title.split(separator: " ").compactMap { $0.first(where: \.isLetter) }
        let result = letters.prefix(2).map(String.init).joined().uppercased()
        return result.isEmpty ? "#" : result
    }

    /// Clears what a recycled row must not show: the in-flight avatar, the prefix, the glyph
    /// and the date (traps.md: a cell keeps its subviews).
    open override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
        imageTask = nil
        avatarImageView.image = nil
        avatarImageView.isHidden = true
        senderPrefixLabel.text = nil
        senderPrefixLabel.isHidden = true
        messageTypeImageView.image = nil
        messageTypeImageView.isHidden = true
        dateLabel.text = nil
    }
}
