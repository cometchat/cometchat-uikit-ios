import UIKit
import CometChatCore

/// One tab of the reaction list's strip: "All 8" or "❤️ 3" and, when active, a 3 pt bar.
///
/// v5's `ReactionListCollectionCell` (`ReactionListCollectionCell.swift:11-81` @ 0ae93423b) was
/// internal and rebuilt its subviews on every `build()`; this one is `open`, built once,
/// configured per reuse, and replaceable through ``CometChatReactionList/tabCellClass``.
@objc(ReactionListTabCell)
@MainActor
open class ReactionListTabCell: UICollectionViewCell {

    @objc public static let reuseIdentifier = "ReactionListTabCell"

    /// The label — `bodyMedium`, centred, 8 pt insets, scaled down to half rather than truncated.
    public let label = UILabel()
    /// The 3 pt bar along the bottom, shown on the active tab.
    public let indicatorView = UIView()

    public override init(frame: CGRect) {
        super.init(frame: frame)
        label.translatesAutoresizingMaskIntoConstraints = false
        label.textAlignment = .center
        label.numberOfLines = 1
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        label.adjustsFontForContentSizeCategory = true
        indicatorView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(label)
        contentView.addSubview(indicatorView)
        let inset = ReactionListUIKitMetrics.tabLabelInset
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: inset),
            label.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -inset),
            label.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            indicatorView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            indicatorView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            indicatorView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            indicatorView.heightAnchor.constraint(equalToConstant: ReactionListUIKitMetrics.indicatorHeight),
        ])
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// **Override point.** Draws `tab` — the label from ``ReactionListText``, never the key.
    open func configure(tab: ReactionTab, isActive: Bool, style: ReactionListStyle, theme: CometChatUIKitTheme) {
        label.text = ReactionListText.tabLabel(tab)
        label.font = style.reactionTabTextFont ?? theme.bodyMedium
        label.textColor = isActive ? (style.reactionActiveTabTextColor ?? theme.textHighlight)
                                   : (style.reactionTabTextColor ?? theme.textSecondary)
        contentView.backgroundColor = style.reactionTabBackgroundColor ?? .clear
        indicatorView.backgroundColor = style.reactionTabActiveIndicatorColor ?? theme.primary
        indicatorView.isHidden = !isActive
        accessibilityLabel = ReactionListText.tabAccessibilityLabel(tab)
        accessibilityTraits = isActive ? [.button, .selected] : .button
        accessibilityIdentifier = "cometchat.reactionList.tab.\(tab.id)"
    }
}
