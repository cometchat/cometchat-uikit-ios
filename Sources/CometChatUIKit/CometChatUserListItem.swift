import UIKit
import CometChatCore

/// The users row, as a real `UITableViewCell`.
///
/// The layout is iOS v5's `CometChatListItem` as the users list configures it: a 24-pt check
/// image (in selection mode), a 40-pt avatar with a 14-pt presence dot one point in from its
/// trailing edge, the name, optional subtitle and trailing slots; insets 12 / 16 / 12 / 16 and
/// 12 between the columns — a 64-pt row (`CometChatListItem.swift`:109–118, 184–195;
/// `CometChatUsers.swift`:409–418). The SwiftUI row draws the same.
///
/// `open` and reuse-identified so an integrator can subclass it or register their own
/// (`listItemCellClass`).
@objc(CometChatUserListItem)
open class CometChatUserListItem: UITableViewCell {

    @objc public static let reuseIdentifier = "CometChatUserListItem"

    // MARK: - Subviews (public so subclasses can restyle or reposition)

    /// The selection checkbox. Hidden outside selection mode.
    public let checkImageView = UIImageView()
    /// Initials, shown until (or unless) an image loads.
    public let avatarView = UILabel()
    public let avatarImageView = UIImageView()
    /// The presence dot. Shown for an online user neither side has blocked.
    public let statusIndicatorView = UIView()
    public let titleLabel = UILabel()
    /// Drawn by the cell so it can stop short of the last row.
    public let separatorView = UIView()
    public let avatarContainer = UIView()
    /// Anchor for `set(trailingView:)`. Zero-width until a slot is installed.
    public let trailingContainer = UIView()

    private var slotViews: [UIView] = []
    private var imageTask: Task<Void, Never>?
    private var separatorHeight: NSLayoutConstraint!
    private var separatorLeading: NSLayoutConstraint!
    private var dotSize: [NSLayoutConstraint] = []
    private var avatarSize: [NSLayoutConstraint] = []

    /// The name, and the subtitle slot under it, 5 apart.
    public private(set) lazy var textStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [titleLabel])
        s.axis = .vertical; s.spacing = 5; s.alignment = .leading
        return s
    }()

    /// Checkbox, avatar, text — 12 apart. A stack so hiding the checkbox closes the gap.
    public private(set) lazy var leadingStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [checkImageView, avatarContainer, textStack])
        s.axis = .horizontal; s.spacing = 12; s.alignment = .center
        return s
    }()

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
        selectionStyle = .none
        backgroundColor = .clear
        isAccessibilityElement = true
        accessibilityTraits = .button

        checkImageView.contentMode = .scaleAspectFit
        checkImageView.isHidden = true

        avatarView.textAlignment = .center
        avatarView.clipsToBounds = true
        avatarView.layer.cornerRadius = 20
        avatarView.adjustsFontSizeToFitWidth = true
        avatarView.minimumScaleFactor = 0.3
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.clipsToBounds = true
        avatarImageView.layer.cornerRadius = 20
        avatarImageView.isHidden = true

        // v5's dot: 14 pt, round, a 2-pt ring the colour of the list (V5:207–209). A layer
        // border is drawn inside the bounds, as v5's.
        statusIndicatorView.layer.cornerRadius = 7
        statusIndicatorView.layer.borderWidth = 2
        statusIndicatorView.clipsToBounds = true
        statusIndicatorView.isHidden = true

        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let all: [UIView] = [checkImageView, avatarContainer, avatarView, avatarImageView,
                             statusIndicatorView, textStack, leadingStack, trailingContainer, separatorView]
        all.forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        avatarContainer.addSubview(avatarView)
        avatarContainer.addSubview(avatarImageView)
        avatarContainer.addSubview(statusIndicatorView)
        contentView.addSubview(leadingStack)
        contentView.addSubview(trailingContainer)
        contentView.addSubview(separatorView)

        separatorHeight = separatorView.heightAnchor.constraint(equalToConstant: 1)
        separatorLeading = separatorView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 68)
        dotSize = [statusIndicatorView.widthAnchor.constraint(equalToConstant: 14),
                   statusIndicatorView.heightAnchor.constraint(equalToConstant: 14)]
        avatarSize = [avatarContainer.widthAnchor.constraint(equalToConstant: 40),
                      avatarContainer.heightAnchor.constraint(equalToConstant: 40)]
        let bottom = leadingStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12)
        // The table's own encapsulated height wins a tie while a row is being sized.
        bottom.priority = .init(999)
        NSLayoutConstraint.activate(dotSize + avatarSize + [
            checkImageView.widthAnchor.constraint(equalToConstant: 24),
            checkImageView.heightAnchor.constraint(equalToConstant: 24),
            avatarView.topAnchor.constraint(equalTo: avatarContainer.topAnchor),
            avatarView.bottomAnchor.constraint(equalTo: avatarContainer.bottomAnchor),
            avatarView.leadingAnchor.constraint(equalTo: avatarContainer.leadingAnchor),
            avatarView.trailingAnchor.constraint(equalTo: avatarContainer.trailingAnchor),
            avatarImageView.topAnchor.constraint(equalTo: avatarContainer.topAnchor),
            avatarImageView.bottomAnchor.constraint(equalTo: avatarContainer.bottomAnchor),
            avatarImageView.leadingAnchor.constraint(equalTo: avatarContainer.leadingAnchor),
            avatarImageView.trailingAnchor.constraint(equalTo: avatarContainer.trailingAnchor),
            statusIndicatorView.trailingAnchor.constraint(equalTo: avatarContainer.trailingAnchor, constant: -1),
            statusIndicatorView.bottomAnchor.constraint(equalTo: avatarContainer.bottomAnchor),

            leadingStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            leadingStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            bottom,
            trailingContainer.leadingAnchor.constraint(greaterThanOrEqualTo: leadingStack.trailingAnchor, constant: 8),
            trailingContainer.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            trailingContainer.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            separatorLeading,
            separatorView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            separatorView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            separatorHeight,
        ])
    }

    // MARK: - Configuration

    /// The primary override point.
    open func configure(with user: ChatUser,
                        style: UsersStyle,
                        avatarStyle: AvatarStyle = AvatarStyle(),
                        statusIndicatorStyle: StatusIndicatorStyle = StatusIndicatorStyle(),
                        theme: CometChatUIKitTheme,
                        hideUserStatus: Bool,
                        selectionMode: SelectionMode = .disabled,
                        isSelected: Bool = false,
                        showsSeparator: Bool = false) {
        resetSlots()
        let selecting = selectionMode != .disabled
        let listBackground = style.backgroundColor ?? theme.background1

        titleLabel.text = user.name
        titleLabel.textColor = style.listItemTitleTextColor ?? theme.textPrimary
        titleLabel.font = style.listItemTitleFont ?? theme.heading4Medium
        titleLabel.numberOfLines = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? 0 : 1

        avatarView.text = Self.initials(for: user.name)
        avatarView.backgroundColor = avatarStyle.backgroundColor ?? theme.avatarFallbackBackground
        avatarView.textColor = avatarStyle.textColor ?? theme.avatarFallbackText
        avatarView.font = avatarStyle.textFont ?? theme.heading3Bold           // V5:210
        // v5's 40 unless the style sizes it (V5:409–410) — the pure row's rule; round by default.
        let size = avatarStyle.size > 0 ? avatarStyle.size : 40
        avatarSize.forEach { $0.constant = size }
        separatorLeading.constant = 16 + size + 12
        let radius = avatarStyle.cornerRadius >= 0 ? avatarStyle.cornerRadius : size / 2
        avatarView.layer.cornerRadius = radius
        avatarImageView.layer.cornerRadius = radius
        avatarContainer.layer.borderWidth = avatarStyle.borderWidth
        avatarContainer.layer.borderColor = (avatarStyle.borderColor ?? .clear).cgColor
        avatarContainer.layer.cornerRadius = radius

        // Online, unless hidden or either side has blocked the other (V5:412–418).
        statusIndicatorView.isHidden = hideUserStatus || !user.isOnline || user.isBlocked
        statusIndicatorView.backgroundColor = statusIndicatorStyle.backgroundColor ?? theme.success
        statusIndicatorView.layer.borderColor = (statusIndicatorStyle.borderColor ?? listBackground).cgColor
        statusIndicatorView.layer.borderWidth = statusIndicatorStyle.borderWidth >= 0 ? statusIndicatorStyle.borderWidth : 2
        let dot = statusIndicatorStyle.size > 0 ? statusIndicatorStyle.size : 14
        dotSize.forEach { $0.constant = dot }
        statusIndicatorView.layer.cornerRadius = dot / 2

        checkImageView.isHidden = !selecting
        if selecting {
            checkImageView.image = isSelected
                ? (style.listItemSelectedImage ?? UIImage(systemName: "checkmark.square.fill"))
                : (style.listItemDeSelectedImage ?? UIImage(systemName: "square"))
            checkImageView.tintColor = isSelected
                ? (style.listItemSelectionImageTint ?? theme.iconTintHighlight)
                : (style.listItemDeSelectedImageTint ?? theme.strokeDefault)
        }

        let fill = style.listItemBackground ?? .clear
        contentView.backgroundColor = selecting && isSelected
            ? (style.listItemSelectedBackground ?? theme.background4) : fill   // V5S:162
        contentView.layer.borderWidth = style.listItemBorderWidth
        contentView.layer.borderColor = (style.listItemBorderColor ?? .clear).cgColor
        contentView.layer.cornerRadius = style.listItemCornerRadius

        separatorView.isHidden = !showsSeparator
        separatorView.backgroundColor = style.tableViewSeparator ?? theme.strokeLight
        separatorHeight.constant = style.separatorHeight

        // The label the SwiftUI row speaks, so the two toolkits read alike.
        accessibilityLabel = UsersText.rowLabel(user, hideStatus: hideUserStatus)
        accessibilityIdentifier = "cometchat.users.row.\(user.id)"
        accessibilityTraits = selecting && isSelected ? [.button, .selected] : .button
        loadAvatar(user.avatarURL)
    }

    /// Swaps integrator-supplied views into individual regions of the row — v5's
    /// `set(leadingView:)` / `titleView` / `subtitle` / `trailingView`. A subtitle is added under
    /// the name; the stock row has none.
    open func applySlots(leading: UIView? = nil, title: UIView? = nil,
                         subtitle: UIView? = nil, trailing: UIView? = nil) {
        if let leading {
            [avatarView, avatarImageView, statusIndicatorView].forEach { $0.isHidden = true }
            leading.translatesAutoresizingMaskIntoConstraints = false
            avatarContainer.addSubview(leading)
            NSLayoutConstraint.activate([
                leading.centerXAnchor.constraint(equalTo: avatarContainer.centerXAnchor),
                leading.centerYAnchor.constraint(equalTo: avatarContainer.centerYAnchor),
            ])
            slotViews.append(leading)
        }
        if let title {
            titleLabel.isHidden = true
            textStack.insertArrangedSubview(title, at: 1)
            slotViews.append(title)
        }
        if let subtitle {
            textStack.addArrangedSubview(subtitle)
            slotViews.append(subtitle)
        }
        if let trailing {
            trailing.translatesAutoresizingMaskIntoConstraints = false
            trailingContainer.addSubview(trailing)
            NSLayoutConstraint.activate([
                trailing.leadingAnchor.constraint(equalTo: trailingContainer.leadingAnchor),
                trailing.trailingAnchor.constraint(equalTo: trailingContainer.trailingAnchor),
                trailing.topAnchor.constraint(equalTo: trailingContainer.topAnchor),
                trailing.bottomAnchor.constraint(equalTo: trailingContainer.bottomAnchor),
            ])
            slotViews.append(trailing)
        }
        // A slot is content the user should reach: the row stops being one element (traps.md).
        isAccessibilityElement = slotViews.isEmpty
    }

    /// Loads through Core's shared cache. **Override point** for Kingfisher / Nuke.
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

    /// The SwiftUI avatar's rule, so a name reads the same in both toolkits.
    static func initials(for title: String) -> String {
        let letters = title.split(separator: " ").compactMap { $0.first(where: \.isLetter) }.prefix(2)
        return letters.isEmpty ? "#" : String(letters).uppercased()
    }

    open override func prepareForReuse() {
        super.prepareForReuse()
        resetSlots()
        imageTask?.cancel()
        imageTask = nil
        avatarImageView.image = nil
        avatarImageView.isHidden = true
    }

    /// What a slot changed, put back: the slot views out, the built-in views shown. On reuse, and
    /// at the top of `configure` — the list redraws a changed row in place (`reconfigureRows`),
    /// which hands back the same cell without `prepareForReuse`, and slots must not stack.
    private func resetSlots() {
        slotViews.forEach { $0.removeFromSuperview() }
        slotViews.removeAll()
        titleLabel.isHidden = false
        avatarView.isHidden = false
        isAccessibilityElement = true
    }
}
