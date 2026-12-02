import UIKit
import CometChatCore

/// The reaction list's row, as a real `UITableViewCell` — the fifth list-item sibling, built
/// beside `CometChatUserListItem` in the same shape rather than over it (no presence dot, a 32 pt
/// avatar).
///
/// v5's geometry (`CometChatReactionList.swift:378-423`, `CometChatListItem`): 12 / 16 margins,
/// 12 between the parts, 2 between the name and "Tap to remove", the emoji at the trailing edge.
/// The words come from ``ReactionListText``.
@objc(CometChatReactionListItem)
@MainActor
open class CometChatReactionListItem: UITableViewCell {

    @objc public static let reuseIdentifier = "CometChatReactionListItem"

    // MARK: - Subviews

    /// Initials, shown until (or unless) an image loads. 32 × 32, `heading4Bold`.
    public let avatarView = UILabel()
    /// The avatar image, layered over the initials.
    public let avatarImageView = UIImageView()
    /// "You" or the name.
    public let titleLabel = UILabel()
    /// "Tap to remove" on my row; hidden on another's.
    public let subtitleLabel = UILabel()
    /// The emoji, trailing.
    public let tailLabel = UILabel()
    /// The opt-in separator under the row.
    let separatorView = UIView()

    lazy var textStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        s.axis = .vertical
        s.spacing = ReactionListUIKitMetrics.titleSpacing
        s.alignment = .leading
        return s
    }()

    private var slotViews: [UIView] = []
    private var imageTask: Task<Void, Never>?
    private var separatorHeight: NSLayoutConstraint?
    private(set) var rowAccessibilityLabel: String?

    public override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    /// **Override point.** Builds the row; change the layout without reimplementing the cell.
    open func setupViews() {
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        let m = ReactionListUIKitMetrics.self

        avatarView.translatesAutoresizingMaskIntoConstraints = false
        avatarView.textAlignment = .center
        avatarView.layer.cornerRadius = m.avatarSize / 2
        avatarView.clipsToBounds = true
        avatarView.adjustsFontSizeToFitWidth = true
        avatarView.minimumScaleFactor = 0.3
        avatarView.adjustsFontForContentSizeCategory = true

        avatarImageView.translatesAutoresizingMaskIntoConstraints = false
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.clipsToBounds = true
        avatarImageView.layer.cornerRadius = m.avatarSize / 2
        avatarImageView.isHidden = true

        for label in [titleLabel, subtitleLabel, tailLabel] {
            label.adjustsFontForContentSizeCategory = true
        }
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.numberOfLines = 1
        subtitleLabel.numberOfLines = 1
        subtitleLabel.isHidden = true
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        tailLabel.textAlignment = .right
        tailLabel.translatesAutoresizingMaskIntoConstraints = false
        tailLabel.setContentHuggingPriority(.required, for: .horizontal)
        tailLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        textStack.translatesAutoresizingMaskIntoConstraints = false
        separatorView.translatesAutoresizingMaskIntoConstraints = false
        separatorView.isHidden = true

        titleLabel.accessibilityIdentifier = "cometchat.reactionList.row.title"
        subtitleLabel.accessibilityIdentifier = "cometchat.reactionList.row.subtitle"
        tailLabel.accessibilityIdentifier = "cometchat.reactionList.row.tail"

        [avatarView, avatarImageView, textStack, tailLabel, separatorView].forEach(contentView.addSubview)
        let separatorHeight = separatorView.heightAnchor.constraint(equalToConstant: 1)
        self.separatorHeight = separatorHeight
        NSLayoutConstraint.activate([
            avatarView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: m.rowHorizontalMargin),
            avatarView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            avatarView.widthAnchor.constraint(equalToConstant: m.avatarSize),
            avatarView.heightAnchor.constraint(equalToConstant: m.avatarSize),
            avatarView.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: m.rowVerticalMargin),

            avatarImageView.leadingAnchor.constraint(equalTo: avatarView.leadingAnchor),
            avatarImageView.trailingAnchor.constraint(equalTo: avatarView.trailingAnchor),
            avatarImageView.topAnchor.constraint(equalTo: avatarView.topAnchor),
            avatarImageView.bottomAnchor.constraint(equalTo: avatarView.bottomAnchor),

            textStack.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: m.rowSpacing),
            textStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            textStack.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: m.rowVerticalMargin),
            textStack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -m.rowVerticalMargin),

            tailLabel.leadingAnchor.constraint(greaterThanOrEqualTo: textStack.trailingAnchor, constant: m.rowSpacing),
            tailLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -m.rowHorizontalMargin),
            tailLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            separatorView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: m.itemSeparatorInset),
            separatorView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -m.itemSeparatorInset),
            separatorView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            separatorHeight,

            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: m.avatarSize + 2 * m.rowVerticalMargin),
        ])
    }

    // MARK: - Configuration

    /// The controller's avatar style for the next ``configure(with:style:itemStyle:theme:showsSeparator:)``
    /// — v5's `listItem.avatar.style = avatarStyle`. `nil` reads ``CometChatReactionList/avatarStyle``.
    var avatarStyle: AvatarStyle?

    /// **The primary override point.** Draws `user` with `style`; `itemStyle`, when set, wins
    /// over the style's row fields (v5's `listItem.style = listItemStyle`).
    open func configure(with user: ReactedUser, style: ReactionListStyle, itemStyle: ReactionListItemStyle?,
                        theme: CometChatUIKitTheme, showsSeparator: Bool) {
        let avatarStyle = self.avatarStyle ?? CometChatReactionList.avatarStyle
        titleLabel.text = ReactionListText.title(for: user)
        titleLabel.font = itemStyle?.titleTextFont ?? style.titleTextFont ?? theme.bodyMedium
        titleLabel.textColor = itemStyle?.titleTextColor ?? style.titleTextColor ?? theme.textPrimary

        let subtitle = ReactionListText.subtitle(for: user)
        subtitleLabel.text = subtitle
        subtitleLabel.isHidden = subtitle == nil
        subtitleLabel.font = itemStyle?.subtitleTextFont ?? style.subTitleTextFont ?? theme.caption1Regular
        subtitleLabel.textColor = itemStyle?.subtitleTextColor ?? style.subTitleTextColor ?? theme.textSecondary

        tailLabel.text = user.emoji
        tailLabel.font = itemStyle?.tailViewTextFont ?? style.tailViewTextFont ?? theme.heading2Regular
        tailLabel.textColor = itemStyle?.tailViewTextColor ?? style.tailViewTextColor ?? theme.textPrimary

        avatarView.text = Self.initials(for: user.name)
        avatarView.backgroundColor = avatarStyle.backgroundColor ?? theme.avatarFallbackBackground
        avatarView.textColor = avatarStyle.textColor ?? theme.avatarFallbackText
        avatarView.font = avatarStyle.textFont ?? theme.heading4Bold

        separatorView.isHidden = !showsSeparator
        separatorView.backgroundColor = itemStyle?.separatorColor ?? theme.strokeLight
        separatorHeight?.constant = itemStyle?.separatorHeight ?? 1

        rowAccessibilityLabel = ReactionListText.rowAccessibilityLabel(user)
        isAccessibilityElement = slotViews.isEmpty
        accessibilityLabel = rowAccessibilityLabel
        accessibilityTraits = .button
        accessibilityIdentifier = "cometchat.reactionList.row.\(user.id)"

        loadAvatar(user.avatarURL)
    }

    /// Swaps integrator views into regions of the row — v5's `set(leadingView:)` / title /
    /// subtitle / `tail`. The row then stops being one accessibility element, so the slot can be
    /// found (traps.md).
    open func applySlots(leading: UIView? = nil, title: UIView? = nil,
                         subtitle: UIView? = nil, trailing: UIView? = nil) {
        if let leading {
            avatarView.isHidden = true
            avatarImageView.isHidden = true
            pin(leading, over: avatarView)
        }
        if let title { replace(titleLabel, with: title) }
        if let subtitle {
            // Consulted for every row, mine or not (Compose `ReactedUserItem.kt:140-152`).
            replace(subtitleLabel, with: subtitle)
        }
        if let trailing {
            tailLabel.isHidden = true
            pin(trailing, over: tailLabel, trailing: true)
        }
        if !slotViews.isEmpty { isAccessibilityElement = false }
    }

    /// Replaces the whole row's content with `view`; the cell stays selectable.
    func install(itemView view: UIView) {
        [avatarView, avatarImageView, textStack, tailLabel].forEach { $0.isHidden = true }
        view.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            view.topAnchor.constraint(equalTo: contentView.topAnchor),
            view.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])
        slotViews.append(view)
        isAccessibilityElement = false
    }

    private func replace(_ existing: UILabel, with custom: UIView) {
        existing.isHidden = true
        guard let index = textStack.arrangedSubviews.firstIndex(of: existing) else { return }
        textStack.insertArrangedSubview(custom, at: index + 1)
        slotViews.append(custom)
    }

    private func pin(_ custom: UIView, over anchor: UIView, trailing: Bool = false) {
        custom.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(custom)
        NSLayoutConstraint.activate([
            trailing ? custom.trailingAnchor.constraint(equalTo: anchor.trailingAnchor)
                     : custom.leadingAnchor.constraint(equalTo: anchor.leadingAnchor),
            custom.centerYAnchor.constraint(equalTo: anchor.centerYAnchor),
        ])
        slotViews.append(custom)
    }

    /// **Override point.** Loads through Core's shared cache.
    open func loadAvatar(_ url: URL?) {
        imageTask?.cancel()
        avatarImageView.isHidden = true
        avatarImageView.image = nil
        guard let url else { return }
        imageTask = Task { [weak self] in
            let image = await CometChatImageLoader.shared.image(for: url)
            guard !Task.isCancelled, let self, let image else { return }
            self.avatarImageView.image = image
            self.avatarImageView.isHidden = self.avatarView.isHidden
        }
    }

    /// The same rule as the SwiftUI avatar, so a name renders identically in both.
    static func initials(for title: String) -> String {
        let letters = title.split(separator: " ").compactMap { $0.first(where: \.isLetter) }
        let result = letters.prefix(2).map(String.init).joined().uppercased()
        return result.isEmpty ? "#" : result
    }

    /// Clears every slot, the in-flight avatar load, the subtitle and the tail — a cell keeps its
    /// subviews, and "Tap to remove" must not follow a reused cell onto another's row (traps.md).
    open override func prepareForReuse() {
        super.prepareForReuse()
        slotViews.forEach { $0.removeFromSuperview() }
        slotViews.removeAll()
        [avatarView, textStack, titleLabel, tailLabel].forEach { $0.isHidden = false }
        subtitleLabel.isHidden = true
        subtitleLabel.text = nil
        tailLabel.text = nil
        separatorView.isHidden = true
        imageTask?.cancel()
        imageTask = nil
        avatarImageView.image = nil
        avatarImageView.isHidden = true
        isAccessibilityElement = true
    }
}
