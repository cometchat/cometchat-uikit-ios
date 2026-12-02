import UIKit
import CometChatCore

/// One chip as v5 describes it (`NotificationFeedFilterChipsView.swift:11-16`) — v5's public name.
public struct FilterChipData: Equatable, Sendable {
    public let id: String
    public let label: String
    public var isActive: Bool
    public var unreadCount: Int

    public init(id: String, label: String, isActive: Bool, unreadCount: Int) {
        self.id = id
        self.label = label
        self.isActive = isActive
        self.unreadCount = unreadCount
    }

    init(_ chip: NotificationFeedFilterChip) {
        self.init(id: chip.id, label: chip.label, isActive: chip.isActive, unreadCount: chip.unreadCount)
    }

    /// The badge: the count, capped "99+" (Android, CC `:148`); `nil` for none.
    public var badgeText: String? {
        NotificationFeedFilterChip(id: id, label: label, isActive: isActive, unreadCount: unreadCount).badgeText
    }
}

/// v5's chip rail (V5CH): a 50-pt horizontally scrolling row of 34-pt chips, 8 apart, inset 16 / 8,
/// on the header colour. Each chip is a control, so VoiceOver reads it as a button.
@objc(NotificationFeedFilterChipsView)
@MainActor
open class NotificationFeedFilterChipsView: UIView {

    /// What the rail shows, in order.
    public private(set) var chips: [FilterChipData] = []
    /// A chip was tapped — its category, `nil` for "All".
    var onChipSelected: ((String?) -> Void)?
    var style = NotificationFeedStyle()
    var theme = CometChatUIKitTheme.shared

    let scrollView = UIScrollView()
    let stackView = UIStackView()

    public override init(frame: CGRect) {
        super.init(frame: frame)
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.alwaysBounceHorizontal = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .horizontal
        stackView.spacing = 8
        stackView.alignment = .center
        stackView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)
        scrollView.addSubview(stackView)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 8),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -8),
            stackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            stackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            stackView.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor, constant: -16),
        ])
        accessibilityIdentifier = "cometchat.notificationFeed.chips"
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Replaces the chips — the store's `filterChips`.
    func update(_ chips: [NotificationFeedFilterChip]) {
        let data = chips.map(FilterChipData.init)
        guard data != self.chips || stackView.arrangedSubviews.count != data.count else { return }
        self.chips = data
        render()
    }

    /// Re-draws with the current style.
    func render() {
        backgroundColor = style.headerBackgroundColor ?? theme.background1
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for chip in chips {
            let control = NotificationFeedChipControl(chip: chip, style: style, theme: theme)
            control.addAction(UIAction { [weak self] _ in self?.select(chip) }, for: .touchUpInside)
            stackView.addArrangedSubview(control)
        }
    }

    /// The chip's tap — `nil` for "All" (V5CH `:254-262`).
    func select(_ chip: FilterChipData) {
        onChipSelected?(chip.id == NotificationFeedFilterChip.allID ? nil : chip.id)
    }
}

/// One chip (V5CH `:130-250`): the label, then the badge 6 pt after it.
@MainActor
final class NotificationFeedChipControl: UIControl {
    let titleLabel = UILabel()
    let badgeLabel = PaddedLabel()
    let chip: FilterChipData

    init(chip: FilterChipData, style: NotificationFeedStyle, theme: CometChatUIKitTheme) {
        self.chip = chip
        super.init(frame: .zero)
        let active = chip.isActive
        titleLabel.text = chip.label
        titleLabel.font = active ? (style.chipActiveTextFont ?? theme.bodyBold) : (style.chipInactiveTextFont ?? theme.bodyBold)
        titleLabel.textColor = active ? (style.chipActiveTextColor ?? theme.white)
                                      : (style.chipInactiveTextColor ?? theme.textSecondary)
        titleLabel.adjustsFontForContentSizeCategory = true
        backgroundColor = active ? (style.chipActiveBackgroundColor ?? theme.primary)
                                 : (style.chipInactiveBackgroundColor ?? theme.background1)
        layer.borderWidth = active ? 0 : style.chipBorderWidth
        layer.borderColor = (style.chipBorderColor ?? theme.strokeDefault).cgColor
        layer.cornerRadius = style.chipCornerRadius
        clipsToBounds = true

        badgeLabel.insets = UIEdgeInsets(top: 2, left: 6, bottom: 2, right: 6)        // V5CH :208-213
        badgeLabel.text = chip.badgeText
        badgeLabel.isHidden = chip.badgeText == nil
        badgeLabel.font = style.badgeTextFont ?? theme.caption1Medium
        badgeLabel.adjustsFontForContentSizeCategory = true
        badgeLabel.textAlignment = .center
        badgeLabel.textColor = active ? (style.badgeActiveTextColor ?? theme.textHighlight)
                                      : (style.badgeInactiveTextColor ?? theme.white)
        badgeLabel.backgroundColor = active ? (style.badgeActiveBackgroundColor ?? theme.extendedPrimary50)
                                            : (style.badgeInactiveBackgroundColor ?? theme.neutral600)
        badgeLabel.layer.borderWidth = active ? 1 : 0
        badgeLabel.layer.borderColor = (style.badgeActiveBorderColor ?? theme.extendedPrimary200).cgColor
        badgeLabel.layer.cornerRadius = 10
        badgeLabel.clipsToBounds = true

        let row = UIStackView(arrangedSubviews: [titleLabel, badgeLabel])
        row.axis = .horizontal
        row.spacing = 6
        row.alignment = .center
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 34),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
            row.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 6),
        ])

        isAccessibilityElement = true
        accessibilityLabel = chip.label
        accessibilityValue = chip.badgeText
        accessibilityTraits = active ? [.button, .selected] : .button
        accessibilityIdentifier = "cometchat.notificationFeed.chip.\(chip.id)"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}
