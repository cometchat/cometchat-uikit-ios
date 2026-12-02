import UIKit
import CometChatCore

/// The call log row, as a real `UITableViewCell`.
///
/// The layout is iOS v5's `CometChatListItem` as the call log configures it (V5CL:250-330;
/// gaps.md CX7): a 48-pt avatar · 12 · the name, in `error` when the call was missed · 5 below,
/// a 16-pt direction icon, 5, and the date · the call-back glyph, 24 pt, centred, 16 from the
/// trailing edge, with a 44 × 44 target (v5's is 24 × 24 — not copied). Insets 12 / 16 / 12 / 16.
/// No status text, no duration, no selection. The words come from Core's `CallLogsText`, as the
/// SwiftUI row's do; the date is handed in, already written.
///
/// Two accessibility elements, as the SwiftUI row's: the row, with Core's label, and the
/// call-back button.
///
/// `open` and reuse-identified so an integrator can subclass it or register their own.
@objc(CometChatCallLogListItem)
open class CometChatCallLogListItem: UITableViewCell {

    @objc public static let reuseIdentifier = "CometChatCallLogListItem"

    // MARK: - Subviews (public so subclasses can restyle or reposition)

    /// Holds the avatar, or the leading slot.
    public let avatarContainer = UIView()
    public let titleLabel = UILabel()
    public let directionImageView = UIImageView()
    public let dateLabel = UILabel()
    /// The call-back button. A direct child of the content view, so its 44-pt target is not
    /// clipped by a smaller parent's hit test.
    public let callButton: UIButton = HitAreaButton(type: .system)
    /// Anchor for `set(trailView:)`. Zero-width until a slot is installed.
    public let trailingContainer = UIView()
    /// Drawn by the cell so it can stop short of the last row.
    public let separatorView = UIView()

    /// The call-back button's tap. The list sets it; a subclass may call it.
    public var onCallBackTapped: (() -> Void)?

    public private(set) lazy var subtitleStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [directionImageView, dateLabel])
        s.axis = .horizontal; s.spacing = 5; s.alignment = .center
        return s
    }()

    public private(set) lazy var textStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [titleLabel, subtitleStack])
        s.axis = .vertical; s.spacing = 5; s.alignment = .leading
        return s
    }()

    let avatar = CallAvatarView()
    /// The row's own element beside the call-back button — never the cell itself in its own
    /// `accessibilityElements`, which loops the tree (traps.md).
    private lazy var rowElement = UIAccessibilityElement(accessibilityContainer: self)
    private var slotViews: [UIView] = []
    private var separatorHeight: NSLayoutConstraint!
    private var avatarWidth: NSLayoutConstraint!
    private var avatarHeight: NSLayoutConstraint!
    private var textToCallButton: NSLayoutConstraint!
    private var textToTrailing: NSLayoutConstraint!

    /// The call-back glyph's point size: v5 sets an unconfigured symbol on a 24-pt button, which
    /// draws it at its natural 17 pt (V5CL:310-323).
    static let callGlyphPointSize: CGFloat = 17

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

        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        titleLabel.accessibilityIdentifier = "cometchat.callLogs.title"
        dateLabel.adjustsFontForContentSizeCategory = true
        dateLabel.lineBreakMode = .byTruncatingTail
        dateLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        directionImageView.contentMode = .scaleAspectFit

        callButton.accessibilityLabel = CometChatStrings.a11yCallBack
        callButton.accessibilityIdentifier = CallLogsAccessibilityID.callBack
        callButton.addTarget(self, action: #selector(callButtonTapped), for: .touchUpInside)

        let all: [UIView] = [avatarContainer, avatar, directionImageView, textStack, callButton,
                             trailingContainer, separatorView]
        all.forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        avatarContainer.addSubview(avatar)
        contentView.addSubview(avatarContainer)
        contentView.addSubview(textStack)
        contentView.addSubview(trailingContainer)
        contentView.addSubview(callButton)
        contentView.addSubview(separatorView)

        separatorHeight = separatorView.heightAnchor.constraint(equalToConstant: 1)
        avatarWidth = avatarContainer.widthAnchor.constraint(equalToConstant: 48)
        avatarHeight = avatarContainer.heightAnchor.constraint(equalToConstant: 48)
        // Centred on the avatar while the text fits beside it; at accessibility sizes the text
        // grows from the top and the row with it.
        let textCentre = textStack.centerYAnchor.constraint(equalTo: avatarContainer.centerYAnchor)
        textCentre.priority = .defaultHigh
        let textBottom = textStack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -12)
        let avatarBottom = avatarContainer.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12)
        // The table's own encapsulated height wins a tie while a row is being sized.
        avatarBottom.priority = .init(999)
        textToCallButton = textStack.trailingAnchor.constraint(lessThanOrEqualTo: callButton.leadingAnchor, constant: -8)
        textToTrailing = textStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingContainer.leadingAnchor,
                                                             constant: -8)

        NSLayoutConstraint.activate([
            avatarWidth, avatarHeight,
            avatarContainer.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            avatarContainer.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            avatarBottom,
            avatar.topAnchor.constraint(equalTo: avatarContainer.topAnchor),
            avatar.bottomAnchor.constraint(equalTo: avatarContainer.bottomAnchor),
            avatar.leadingAnchor.constraint(equalTo: avatarContainer.leadingAnchor),
            avatar.trailingAnchor.constraint(equalTo: avatarContainer.trailingAnchor),

            directionImageView.widthAnchor.constraint(equalToConstant: 16),
            directionImageView.heightAnchor.constraint(equalToConstant: 16),

            textStack.leadingAnchor.constraint(equalTo: avatarContainer.trailingAnchor, constant: 12),
            textCentre,
            textStack.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 12),
            textBottom,
            textToCallButton,

            callButton.widthAnchor.constraint(equalToConstant: 24),
            callButton.heightAnchor.constraint(equalToConstant: 24),
            callButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            callButton.centerYAnchor.constraint(equalTo: avatarContainer.centerYAnchor),

            trailingContainer.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            trailingContainer.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            trailingContainer.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor),

            separatorView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            separatorView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            separatorView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            separatorHeight,
        ])

        isAccessibilityElement = false
        rowElement.accessibilityTraits = .button
        rowElement.accessibilityIdentifier = CallLogsAccessibilityID.row
    }

    // MARK: - Configuration

    /// The primary override point.
    ///
    /// - Parameters:
    ///   - dateText: the date line, from `CallLogsText.date(for:…)` — the row formats nothing.
    ///   - showsCallButton: the list's decision — a group log has none unless the host handles
    ///     the tap (plan D13).
    open func configure(with log: ChatCallLog,
                        dateText: String,
                        style: CallLogStyle,
                        dateStyle: DateStyle? = nil,
                        avatarStyle: AvatarStyle? = nil,
                        theme: CometChatUIKitTheme,
                        showsCallButton: Bool,
                        showsSeparator: Bool = false) {
        let party = log.counterpart
        let missed = log.direction == .missed

        titleLabel.text = party.name
        titleLabel.textColor = missed
            ? (style.missedCallTitleColor ?? theme.error)
            : (style.listItemTitleTextColor ?? theme.textPrimary)
        titleLabel.font = style.listItemTitleFont ?? theme.heading4Medium
        let large = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        titleLabel.numberOfLines = large ? 0 : 1
        dateLabel.numberOfLines = large ? 0 : 1

        dateLabel.text = dateText
        dateLabel.font = dateStyle?.textFont ?? style.listItemSubTitleFont ?? theme.bodyRegular
        dateLabel.textColor = dateStyle?.textColor ?? style.listItemSubTitleTextColor ?? theme.textSecondary

        let icon = Self.directionIcon(log.direction, style: style)
        // The arrows point the way the call went; right-to-left mirrors them (plan §4 state 15).
        directionImageView.image = icon.image.imageFlippedForRightToLeftLayoutDirection()
        directionImageView.tintColor = icon.tint ?? Self.defaultDirectionTint(log.direction, theme: theme)
        directionImageView.accessibilityIdentifier = CallLogsAccessibilityID.direction(log.direction.rawValue)

        let requested: CGFloat = avatarStyle?.size ?? 0
        let side: CGFloat = requested > 0 ? requested : 48                                 // V5CL:264-265
        avatarWidth.constant = side
        avatarHeight.constant = side
        avatar.configure(name: party.name, url: party.avatarURL,
                         background: avatarStyle?.backgroundColor ?? theme.extendedPrimary500,
                         textColor: avatarStyle?.textColor ?? theme.white,
                         font: avatarStyle?.textFont ?? theme.heading2Bold)

        let isVideo = log.kind == .video
        let glyph = (isVideo ? style.videoCallIcon : style.audioCallIcon)
            ?? UIImage(systemName: isVideo ? "video" : "phone",
                       withConfiguration: UIImage.SymbolConfiguration(pointSize: Self.callGlyphPointSize))
        callButton.setImage(glyph?.withRenderingMode(.alwaysTemplate), for: .normal)
        callButton.tintColor = (isVideo ? style.videoCallIconTint : style.audioCallIconTint) ?? theme.iconTintPrimary
        setCallButtonShown(showsCallButton)

        // v5's opaque background1 (`CallLogStyle.listItemBackground`): a styled list keeps its own
        // colour around the rows, the rows keep theirs.
        contentView.backgroundColor = style.listItemBackground ?? theme.background1
        contentView.layer.borderWidth = style.listItemBorderWidth
        contentView.layer.borderColor = (style.listItemBorderColor ?? .clear).cgColor
        contentView.layer.cornerRadius = style.listItemCornerRadius

        separatorView.isHidden = !showsSeparator
        separatorView.backgroundColor = style.tableViewSeparator ?? style.separatorColor ?? theme.strokeLight
        separatorHeight.constant = style.separatorHeight

        // The label the SwiftUI row speaks, so the two toolkits read alike.
        rowElement.accessibilityLabel = CallLogsText.accessibilityLabel(for: log)
        updateAccessibilityElements()
    }

    /// The default icon for a direction, with its tint when the style sets one. The missed
    /// icon is the host app's `missedCall` asset when it ships one (v5 looked for it), else the
    /// Kit's (gaps.md CX8).
    static func directionIcon(_ direction: ChatCallDirection,
                              style: CallLogStyle) -> (image: UIImage, tint: UIColor?) {
        switch direction {
        case .incoming:
            return ((style.incomingCallIcon ?? UIImage(systemName: "arrow.down.left") ?? UIImage())
                .withRenderingMode(.alwaysTemplate), style.incomingCallIconTint)
        case .outgoing:
            return ((style.outgoingCallIcon ?? UIImage(systemName: "arrow.up.right") ?? UIImage())
                .withRenderingMode(.alwaysTemplate), style.outgoingCallIconTint)
        case .missed:
            let image = style.missedCallIcon ?? UIImage(named: "missedCall") ?? CometChatAsset.callMissed.uiImage
            return (image.withRenderingMode(.alwaysTemplate), style.missedCallIconTint)
        }
    }

    static func defaultDirectionTint(_ direction: ChatCallDirection, theme: CometChatUIKitTheme) -> UIColor {
        direction == .missed ? theme.error : theme.success
    }

    private func setCallButtonShown(_ shown: Bool) {
        callButton.isHidden = !shown
        let hasTrailingSlot = !trailingContainer.subviews.isEmpty
        textToCallButton.isActive = shown && !hasTrailingSlot
        textToTrailing.isActive = !textToCallButton.isActive
    }

    /// Swaps integrator-supplied views into individual regions of the row — v5's
    /// `set(leadingView:)` / `titleView` / `subtitleView` / `trailView`. A trail view replaces
    /// the call-back button.
    open func applySlots(leading: UIView? = nil, title: UIView? = nil,
                         subtitle: UIView? = nil, trailing: UIView? = nil) {
        if let leading {
            avatar.isHidden = true
            leading.translatesAutoresizingMaskIntoConstraints = false
            avatarContainer.addSubview(leading)
            NSLayoutConstraint.activate([
                leading.centerXAnchor.constraint(equalTo: avatarContainer.centerXAnchor),
                leading.centerYAnchor.constraint(equalTo: avatarContainer.centerYAnchor),
            ])
            slotViews.append(leading)
        }
        if let title { replace(titleLabel, with: title) }
        if let subtitle { replace(subtitleStack, with: subtitle) }
        if let trailing {
            callButton.isHidden = true
            trailing.translatesAutoresizingMaskIntoConstraints = false
            trailingContainer.addSubview(trailing)
            NSLayoutConstraint.activate([
                trailing.leadingAnchor.constraint(equalTo: trailingContainer.leadingAnchor),
                trailing.trailingAnchor.constraint(equalTo: trailingContainer.trailingAnchor),
                trailing.topAnchor.constraint(equalTo: trailingContainer.topAnchor),
                trailing.bottomAnchor.constraint(equalTo: trailingContainer.bottomAnchor),
            ])
            slotViews.append(trailing)
            textToCallButton.isActive = false
            textToTrailing.isActive = true
        }
        updateAccessibilityElements()
    }

    private func replace(_ existing: UIView, with custom: UIView) {
        existing.isHidden = true
        guard let index = textStack.arrangedSubviews.firstIndex(of: existing) else { return }
        textStack.insertArrangedSubview(custom, at: index + 1)
        slotViews.append(custom)
    }

    /// The row, then the call-back button when it shows. A slot's views stay reachable: they are
    /// listed after the row instead of being hidden inside it (traps.md).
    private func updateAccessibilityElements() {
        var elements: [Any] = [rowElement]
        elements.append(contentsOf: slotViews)
        if !callButton.isHidden { elements.append(callButton) }
        accessibilityElements = elements
    }

    open override func layoutSubviews() {
        super.layoutSubviews()
        // The row's own area: everything up to the call-back target.
        var frame = contentView.frame
        if !callButton.isHidden { frame.size.width = max(0, callButton.frame.minX - 10) }
        rowElement.accessibilityFrameInContainerSpace = frame
    }

    @objc private func callButtonTapped() { onCallBackTapped?() }

    open override func prepareForReuse() {
        super.prepareForReuse()
        slotViews.forEach { $0.removeFromSuperview() }
        slotViews.removeAll()
        titleLabel.isHidden = false
        subtitleStack.isHidden = false
        avatar.isHidden = false
        avatar.reset()
        callButton.isHidden = false
        onCallBackTapped = nil
    }
}
