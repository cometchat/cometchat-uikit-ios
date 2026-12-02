import UIKit
import CometChatCore

/// The groups row, as a real `UITableViewCell`.
///
/// The layout is iOS v5's `CometChatListItem` as the groups list configures it: a 24-pt check
/// image (in selection mode), a 40-pt avatar with the 14-pt group-type badge one point in from
/// its trailing edge, the name and the member line 5 pt apart, a trailing container; insets
/// 12 / 16 / 12 / 16 and 12 between the columns (`CometChatListItem.swift`:68–70, 110–115,
/// 183–192). The words come from `GroupsText`, as the SwiftUI row's do.
///
/// `open` and reuse-identified so an integrator can subclass it or register their own.
@objc(CometChatGroupListItem)
open class CometChatGroupListItem: UITableViewCell {

    @objc public static let reuseIdentifier = "CometChatGroupListItem"

    // MARK: - Subviews (public so subclasses can restyle or reposition)

    /// The selection checkbox. Hidden outside selection mode.
    public let checkImageView = UIImageView()
    /// Initials, shown until (or unless) an image loads.
    public let avatarView = UILabel()
    public let avatarImageView = UIImageView()
    /// The private / password badge's disc.
    public let statusIndicatorView = UIView()
    public let statusIndicatorImageView = UIImageView()
    public let titleLabel = UILabel()
    public let subtitleLabel = UILabel()
    /// Drawn by the cell so it can stop short of the last row.
    public let separatorView = UIView()

    private var slotViews: [UIView] = []
    private var imageTask: Task<Void, Never>?
    private var separatorHeight: NSLayoutConstraint!

    public private(set) lazy var textStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        s.axis = .vertical; s.spacing = 5; s.alignment = .leading
        return s
    }()

    /// Checkbox, avatar, text — 12 apart. A stack so hiding the checkbox closes the gap.
    public private(set) lazy var leadingStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [checkImageView, avatarContainer, textStack])
        s.axis = .horizontal; s.spacing = 12; s.alignment = .center
        return s
    }()

    public let avatarContainer = UIView()

    /// Anchor for `set(trailingView:)`. Zero-width until a slot is installed.
    public let trailingContainer = UIView()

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

        statusIndicatorView.layer.cornerRadius = 7
        statusIndicatorView.layer.borderWidth = 2
        statusIndicatorView.clipsToBounds = true
        statusIndicatorView.isHidden = true
        statusIndicatorImageView.contentMode = .scaleAspectFit

        for label in [titleLabel, subtitleLabel] {
            label.adjustsFontForContentSizeCategory = true
            label.lineBreakMode = .byTruncatingTail
            label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }

        let all: [UIView] = [checkImageView, avatarContainer, avatarView, avatarImageView, statusIndicatorView,
                             statusIndicatorImageView, textStack, leadingStack, trailingContainer, separatorView]
        all.forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

        avatarContainer.addSubview(avatarView)
        avatarContainer.addSubview(avatarImageView)
        avatarContainer.addSubview(statusIndicatorView)
        statusIndicatorView.addSubview(statusIndicatorImageView)
        contentView.addSubview(leadingStack)
        contentView.addSubview(trailingContainer)
        contentView.addSubview(separatorView)

        separatorHeight = separatorView.heightAnchor.constraint(equalToConstant: 1)
        let bottom = leadingStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12)
        // The table's own encapsulated height wins a tie while a row is being sized.
        bottom.priority = .init(999)

        NSLayoutConstraint.activate([
            checkImageView.widthAnchor.constraint(equalToConstant: 24),
            checkImageView.heightAnchor.constraint(equalToConstant: 24),

            avatarContainer.widthAnchor.constraint(equalToConstant: 40),
            avatarContainer.heightAnchor.constraint(equalToConstant: 40),
            avatarView.topAnchor.constraint(equalTo: avatarContainer.topAnchor),
            avatarView.bottomAnchor.constraint(equalTo: avatarContainer.bottomAnchor),
            avatarView.leadingAnchor.constraint(equalTo: avatarContainer.leadingAnchor),
            avatarView.trailingAnchor.constraint(equalTo: avatarContainer.trailingAnchor),
            avatarImageView.topAnchor.constraint(equalTo: avatarContainer.topAnchor),
            avatarImageView.bottomAnchor.constraint(equalTo: avatarContainer.bottomAnchor),
            avatarImageView.leadingAnchor.constraint(equalTo: avatarContainer.leadingAnchor),
            avatarImageView.trailingAnchor.constraint(equalTo: avatarContainer.trailingAnchor),

            statusIndicatorView.widthAnchor.constraint(equalToConstant: 14),
            statusIndicatorView.heightAnchor.constraint(equalToConstant: 14),
            statusIndicatorView.trailingAnchor.constraint(equalTo: avatarContainer.trailingAnchor, constant: -1),
            statusIndicatorView.bottomAnchor.constraint(equalTo: avatarContainer.bottomAnchor),
            statusIndicatorImageView.centerXAnchor.constraint(equalTo: statusIndicatorView.centerXAnchor),
            statusIndicatorImageView.centerYAnchor.constraint(equalTo: statusIndicatorView.centerYAnchor),
            statusIndicatorImageView.widthAnchor.constraint(equalToConstant: 8),
            statusIndicatorImageView.heightAnchor.constraint(equalToConstant: 8),

            leadingStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            leadingStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            bottom,

            trailingContainer.leadingAnchor.constraint(greaterThanOrEqualTo: leadingStack.trailingAnchor, constant: 8),
            trailingContainer.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            trailingContainer.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            separatorView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            separatorView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            separatorView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            separatorHeight,
        ])
    }

    // MARK: - Configuration

    /// The primary override point.
    open func configure(with group: ChatGroup,
                        style: GroupsStyle,
                        theme: CometChatUIKitTheme,
                        hideGroupType: Bool,
                        selectionMode: SelectionMode = .disabled,
                        isSelected: Bool = false,
                        showsSeparator: Bool = false) {
        resetSlots()
        let selecting = selectionMode != .disabled
        let listBackground = style.backgroundColor ?? theme.background1

        titleLabel.text = group.name
        titleLabel.textColor = style.listItemTitleTextColor ?? theme.textPrimary
        titleLabel.font = style.listItemTitleFont ?? theme.heading4Medium
        titleLabel.numberOfLines = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? 0 : 1

        subtitleLabel.text = GroupsText.members(group.membersCount)
        subtitleLabel.textColor = style.listItemSubTitleTextColor ?? theme.textSecondary
        subtitleLabel.font = style.listItemSubTitleFont ?? theme.bodyRegular

        avatarView.text = Self.initials(for: group.name)
        avatarView.backgroundColor = style.avatarBackgroundColor ?? theme.avatarFallbackBackground
        avatarView.textColor = style.avatarTextColor ?? theme.avatarFallbackText
        avatarView.font = style.avatarTextFont ?? theme.heading2Bold

        applyBadge(group.type, hidden: hideGroupType, style: style, theme: theme, ring: listBackground)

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
        contentView.backgroundColor = selecting && isSelected ? (style.listItemSelectedBackground ?? fill) : fill
        contentView.layer.borderWidth = style.listItemBorderWidth
        contentView.layer.borderColor = (style.listItemBorderColor ?? .clear).cgColor
        contentView.layer.cornerRadius = style.listItemCornerRadius

        separatorView.isHidden = !showsSeparator
        separatorView.backgroundColor = style.tableViewSeparator ?? theme.strokeLight
        separatorHeight.constant = style.separatorHeight

        // The label the SwiftUI row speaks, so the two toolkits read alike.
        accessibilityLabel = GroupsText.rowLabel(group, isSelected: selecting && isSelected)
        accessibilityTraits = selecting && isSelected ? [.button, .selected] : .button

        loadAvatar(group.avatarURL)
    }

    private func applyBadge(_ type: ChatGroup.GroupType, hidden: Bool, style: GroupsStyle,
                            theme: CometChatUIKitTheme, ring: UIColor) {
        statusIndicatorView.layer.borderColor = (style.statusIndicatorBorderColor ?? ring).cgColor
        // A public group has no badge, and hiding the type hides all of it — not v5's bare dot.
        guard !hidden, type != .public else { statusIndicatorView.isHidden = true; return }
        statusIndicatorView.isHidden = false
        let template: (String) -> UIImage? = { UIImage(systemName: $0)?.withRenderingMode(.alwaysTemplate) }
        if type == .private {
            statusIndicatorView.backgroundColor = style.privateGroupImageBackgroundColor ?? theme.success
            statusIndicatorImageView.image = style.privateGroupIcon ?? template("shield.fill")
            statusIndicatorImageView.tintColor = style.privateGroupImageTintColor ?? theme.background1
        } else {
            statusIndicatorView.backgroundColor = style.passwordGroupImageBackgroundColor ?? theme.warning
            statusIndicatorImageView.image = style.protectedGroupIcon ?? template("lock.fill")
            statusIndicatorImageView.tintColor = style.passwordGroupImageTintColor ?? theme.white
        }
    }

    /// Swaps integrator-supplied views into individual regions of the row — v5's
    /// `set(leadingView:)` / `titleView` / `subtitle` / `trailingView`.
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
        if let title { replace(titleLabel, with: title) }
        if let subtitle { replace(subtitleLabel, with: subtitle) }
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
    }

    private func replace(_ existing: UIView, with custom: UIView) {
        existing.isHidden = true
        guard let index = textStack.arrangedSubviews.firstIndex(of: existing) else { return }
        textStack.insertArrangedSubview(custom, at: index + 1)
        slotViews.append(custom)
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
        subtitleLabel.isHidden = false
        avatarView.isHidden = false
        statusIndicatorView.isHidden = true
    }
}
