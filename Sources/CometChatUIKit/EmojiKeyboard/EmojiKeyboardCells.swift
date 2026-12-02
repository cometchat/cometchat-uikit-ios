import UIKit
import CometChatCore

/// v5's keyboard geometry (`CometChatEmojiKeyboard.swift`, `origin/master-v5`) for the UIKit
/// toolkit — the same numbers as the pure layer's `EmojiKeyboardMetrics`, which this module
/// cannot import.
enum EmojiKeyboardLayout {
    static let stripHeight: CGFloat = 50
    static let stripInsets = UIEdgeInsets(top: 0, left: 15, bottom: 0, right: 15)
    static let tabHeight: CGFloat = 24
    static func tabWidth(screenWidth: CGFloat) -> CGFloat { screenWidth / 8 * 0.75 }
    static let cellSize: CGFloat = 30
    static let cellSpacing: CGFloat = 10
    static let gridInsets = UIEdgeInsets(top: 5, left: 15, bottom: 5, right: 15)
    static let headerHeight: CGFloat = 30
    static let headerLeadingInset: CGFloat = 16
    static let glyphPointSize: CGFloat = 30
}

/// One emoji: the glyph at the 30 pt system font in v5's 30 × 30 cell. A label, not v5's
/// rendered image — the same glyph, without 1 570 bitmaps.
class EmojiKeyboardItemCell: UICollectionViewCell {
    static let reuseIdentifier = "cometchat.emojiKeyboard.item"

    let glyphLabel = UILabel()
    private var onLongPress: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        glyphLabel.translatesAutoresizingMaskIntoConstraints = false
        glyphLabel.font = .systemFont(ofSize: EmojiKeyboardLayout.glyphPointSize)
        glyphLabel.textAlignment = .center
        glyphLabel.adjustsFontForContentSizeCategory = false
        contentView.addSubview(glyphLabel)
        NSLayoutConstraint.activate([
            glyphLabel.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            glyphLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
        isAccessibilityElement = true
        accessibilityTraits = .button
        let press = UILongPressGestureRecognizer(target: self, action: #selector(longPressed(_:)))
        press.minimumPressDuration = 0.5
        addGestureRecognizer(press)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with emoji: ChatEmoji, onLongPress: @escaping () -> Void) {
        glyphLabel.text = emoji.emoji
        accessibilityLabel = emoji.emoji
        accessibilityIdentifier = "cometchat.emojiKeyboard.emoji.\(emoji.emoji)"
        self.onLongPress = onLongPress
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        glyphLabel.text = nil
        onLongPress = nil
    }

    @objc private func longPressed(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began { onLongPress?() }
    }

    /// Fires the long press as the recogniser would — for tests, which have no touches.
    func performLongPress() { onLongPress?() }
}

/// One category tab: v5's template icon, aspect-fit in the `screen / 8 × 0.75` × 24 cell,
/// tinted per configure — never cached, so a reused cell cannot keep the wrong colour.
class EmojiCategoryTabCell: UICollectionViewCell {
    static let reuseIdentifier = "cometchat.emojiKeyboard.tab"

    let iconView = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFit
        contentView.addSubview(iconView)
        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: contentView.topAnchor),
            iconView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            iconView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            iconView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
        ])
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with category: ChatEmojiCategory, isSelected: Bool, tint: UIColor, selectedTint: UIColor) {
        iconView.image = EmojiCategoryIcon(categoryId: category.id)?.asset.uiImage.withRenderingMode(.alwaysTemplate)
        iconView.tintColor = isSelected ? selectedTint : tint
        accessibilityLabel = category.name
        accessibilityTraits = isSelected ? [.button, .selected] : .button
        accessibilityIdentifier = "cometchat.emojiKeyboard.tab.\(category.id)"
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        iconView.image = nil
        iconView.tintColor = nil
    }
}

/// A section header: the category's name, 16 in, v5's 14 pt (`CometChatEmojiHeader.xib`).
final class EmojiKeyboardHeaderView: UICollectionReusableView {
    static let reuseIdentifier = "cometchat.emojiKeyboard.header"

    let titleLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.75
        titleLabel.accessibilityTraits = .header
        addSubview(titleLabel)
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: EmojiKeyboardLayout.headerLeadingInset),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with category: ChatEmojiCategory, font: UIFont, color: UIColor) {
        titleLabel.text = category.name
        titleLabel.font = font
        titleLabel.textColor = color
        titleLabel.accessibilityIdentifier = "cometchat.emojiKeyboard.header.\(category.id)"
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        titleLabel.text = nil
    }
}
