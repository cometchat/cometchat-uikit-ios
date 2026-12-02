import UIKit
import CometChatCore

/// One reason chip — v5's `FlagMessageCell` (`FlagMessageCell.swift` on master-v5), public and
/// under v5's name: a label inset 12 / 6 / 12 / 6 in a chip of radius 14 with a 1 pt border.
/// Selected, `extendedPrimary100` / `extendedPrimary200` / `textHighlight`; otherwise
/// `background1` / `strokeDefault` / `textPrimary` — each from the dialog's
/// ``FlagMessageStyle`` when set.
public final class FlagMessageCell: UICollectionViewCell {

    /// The reuse identifier — v5's.
    @objc public static let reuseId = "ReportReasonCell"

    let label = UILabel()
    /// The dialog's style; applied by ``configure(_:)`` and on every selection change.
    var style = FlagMessageStyle() { didSet { applyStyle() } }

    public override var isSelected: Bool {
        didSet { updateAppearance() }
    }

    public override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    /// Not supported: the cell is built in code.
    public required init?(coder: NSCoder) {
        return nil
    }

    private var theme: CometChatUIKitTheme { .shared }

    private func setup() {
        label.adjustsFontForContentSizeCategory = true
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.7
        label.lineBreakMode = .byTruncatingTail
        contentView.addSubview(label)
        label.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            label.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            label.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            label.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),
        ])
        isAccessibilityElement = true
        applyStyle()
    }

    /// Shows `item` — the reason's text, already resolved by the dialog.
    @objc public func configure(_ item: String) {
        label.text = item
        accessibilityLabel = item
    }

    public override func prepareForReuse() {
        super.prepareForReuse()
        label.text = nil
        accessibilityLabel = nil
        accessibilityIdentifier = nil
        isSelected = false
    }

    private func applyStyle() {
        contentView.layer.cornerRadius = style.chipCornerRadius
        contentView.layer.borderWidth = style.chipBorderWidth
        label.font = style.chipTextFont ?? theme.bodyRegular
        updateAppearance()
    }

    private func updateAppearance() {
        if isSelected {
            contentView.backgroundColor = style.chipSelectedBackgroundColor ?? theme.extendedPrimary100
            contentView.layer.borderColor = (style.chipSelectedBorderColor ?? theme.extendedPrimary200).cgColor
            label.textColor = style.chipSelectedTextColor ?? theme.textHighlight
            accessibilityTraits = [.button, .selected]
        } else {
            contentView.backgroundColor = style.chipBackgroundColor ?? theme.background1
            contentView.layer.borderColor = (style.chipBorderColor ?? theme.strokeDefault).cgColor
            label.textColor = style.chipTextColor ?? theme.textPrimary
            accessibilityTraits = .button
        }
    }

    public override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateAppearance()   // the border is a CGColor and does not follow the appearance
    }
}
