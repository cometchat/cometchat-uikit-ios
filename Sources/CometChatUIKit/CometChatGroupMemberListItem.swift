import UIKit
import CometChatCore

/// The member row, as a real `UITableViewCell`.
///
/// The layout is iOS v5's `CometChatListItem` as the members list configures it: a 24-pt
/// check image (in selection mode), a 40-pt avatar with the 14-pt presence dot one point in
/// from its trailing edge, the name — "You" on the viewer's own row — and a tail container
/// holding the scope chip and, after it, a custom trailing view; insets 12 / 16 / 12 / 16 and
/// 12 between the columns (V5LI:68–70, 110–115, 183–192). The words come from
/// `GroupMembersText`, as the SwiftUI row's do.
///
/// `open` and reuse-identified so an integrator can subclass it or register their own.
@objc(CometChatGroupMemberListItem)
open class CometChatGroupMemberListItem: UITableViewCell {

    @objc public static let reuseIdentifier = "CometChatGroupMemberListItem"

    // MARK: - Subviews (public so subclasses can restyle or reposition)

    /// The selection checkbox. Hidden outside selection mode.
    public let checkImageView = UIImageView()
    /// Initials, shown until (or unless) an image loads.
    public let avatarView = UILabel()
    public let avatarImageView = UIImageView()
    /// The presence dot.
    public let statusIndicatorView = UIView()
    public let titleLabel = UILabel()
    /// Drawn by the cell so it can stop short of the last row.
    public let separatorView = UIView()
    public let avatarContainer = UIView()

    private var slotViews: [UIView] = []
    private var imageTask: Task<Void, Never>?
    private var separatorHeight: NSLayoutConstraint!

    /// The name, and under it a custom subtitle when one is set.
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

    /// The scope chip, or a custom trailing view in its place. Empty for a participant.
    public private(set) lazy var tailStack: UIStackView = {
        let s = UIStackView()
        s.axis = .horizontal; s.spacing = 8; s.alignment = .center
        return s
    }()

    /// The chip currently in the tail, if any.
    public private(set) var scopeChip: UIView?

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
        statusIndicatorView.isHidden = true

        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        tailStack.setContentCompressionResistancePriority(.required, for: .horizontal)
        tailStack.setContentHuggingPriority(.required, for: .horizontal)

        let all: [UIView] = [checkImageView, avatarContainer, avatarView, avatarImageView, statusIndicatorView,
                             textStack, leadingStack, tailStack, separatorView]
        all.forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

        avatarContainer.addSubview(avatarView)
        avatarContainer.addSubview(avatarImageView)
        avatarContainer.addSubview(statusIndicatorView)
        contentView.addSubview(leadingStack)
        contentView.addSubview(tailStack)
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

            leadingStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            leadingStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            bottom,

            tailStack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingStack.trailingAnchor, constant: 8),
            tailStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            tailStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            separatorView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            separatorView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            separatorView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            separatorHeight,
        ])
    }

    // MARK: - Configuration

    /// The primary override point.
    /// - Parameters:
    ///   - isOwner: whether this member owns the group — it, not the scope, makes the chip
    ///     say "Owner".
    ///   - chip: the scope chip, from the controller's `configureTailView`; `nil` for none.
    open func configure(with member: ChatGroupMember,
                        isOwner: Bool,
                        viewerUID: String?,
                        style: GroupMembersStyle,
                        theme: CometChatUIKitTheme,
                        hideUserStatus: Bool,
                        chip: UIView?,
                        selectionMode: SelectionMode = .disabled,
                        isSelected: Bool = false,
                        showsSeparator: Bool = false) {
        resetSlots()
        let selecting = selectionMode != .disabled
        let listBackground = style.backgroundColor ?? theme.background1

        titleLabel.text = GroupMembersText.displayName(member, viewerUID: viewerUID)
        titleLabel.textColor = style.listItemTitleTextColor ?? theme.textPrimary
        titleLabel.font = style.listItemTitleFont ?? theme.heading4Medium
        titleLabel.numberOfLines = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? 0 : 1

        avatarView.text = CometChatGroupListItem.initials(for: member.name)
        avatarView.backgroundColor = style.avatarBackgroundColor ?? theme.avatarFallbackBackground
        avatarView.textColor = style.avatarTextColor ?? theme.avatarFallbackText
        avatarView.font = style.avatarTextFont ?? theme.heading2Bold

        // Online or available, as v5 shows it.
        // No dot for a member the user has blocked, or been blocked by.
        statusIndicatorView.isHidden = hideUserStatus || !member.isOnline || member.isBlockedByMe || member.hasBlockedMe
        statusIndicatorView.backgroundColor = style.statusIndicatorColor ?? theme.success
        statusIndicatorView.layer.borderColor = (style.statusIndicatorBorderColor ?? listBackground).cgColor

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

        setChip(chip)

        // The label the SwiftUI row speaks, so the two toolkits read alike.
        accessibilityLabel = GroupMembersText.rowLabel(member, isOwner: isOwner, viewerUID: viewerUID,
                                                       isSelected: selecting && isSelected)
        accessibilityTraits = selecting && isSelected ? [.button, .selected] : .button

        loadAvatar(member.avatarURL)
    }

    private func setChip(_ chip: UIView?) {
        scopeChip?.removeFromSuperview()
        scopeChip = chip
        guard let chip else { return }
        chip.isUserInteractionEnabled = false
        chip.isAccessibilityElement = false
        tailStack.insertArrangedSubview(chip, at: 0)
    }

    /// Swaps integrator-supplied views into individual regions of the row — v5's
    /// `set(leadingView:)` / `titleView` / `subtitleView` / `trailView`.
    ///
    /// **A custom trailing view sits beside the scope chip** (Android's Kotlin row). A custom
    /// subtitle adds a line under the name and leaves the chip.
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
            textStack.insertArrangedSubview(title, at: 0)
            slotViews.append(title)
        }
        if let subtitle {
            textStack.addArrangedSubview(subtitle)
            slotViews.append(subtitle)
        }
        if let trailing {
            tailStack.addArrangedSubview(trailing)
            slotViews.append(trailing)
        }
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
        setChip(nil)
        titleLabel.isHidden = false
        avatarView.isHidden = false
        statusIndicatorView.isHidden = true
    }
}

/// v5's `UsersShimmerView` as the members list shows it: five rows, each a 40-pt disc and one
/// 160 × 22 bar (V5:70–72). The UIKit twin of `CometChatUI`'s `GroupMembersShimmer`.
final class GroupMembersShimmerUIView: UIView {
    static let rowCount = 5
    private var blocks: [UIView] = []

    var surface: UIColor = .systemGray5 { didSet { blocks.forEach { $0.backgroundColor = surface } } }

    init() {
        super.init(frame: .zero)
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityLabel = CometChatStrings.audioLoadingAccessibility
        accessibilityIdentifier = "cometchat.groupmembers.shimmer"

        let rows = UIStackView()
        rows.axis = .vertical
        rows.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rows)
        for _ in 0..<Self.rowCount { rows.addArrangedSubview(makeRow()) }
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: topAnchor),
            rows.leadingAnchor.constraint(equalTo: leadingAnchor),
            rows.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func block(_ width: CGFloat, _ height: CGFloat, radius: CGFloat) -> UIView {
        let v = UIView()
        v.backgroundColor = surface
        v.layer.cornerRadius = radius
        v.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([v.widthAnchor.constraint(equalToConstant: width),
                                     v.heightAnchor.constraint(equalToConstant: height)])
        blocks.append(v)
        return v
    }

    private func makeRow() -> UIView {
        let row = UIStackView(arrangedSubviews: [block(40, 40, radius: 20), block(160, 22, radius: 11), UIView()])
        row.axis = .horizontal; row.spacing = 12; row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = .init(top: 12, leading: 16, bottom: 12, trailing: 16)
        return row
    }
}
