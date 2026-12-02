import UIKit
import CometChatCore

// The chat history's views — v5's, in UIKit (aiassistantchathistory/plan.md §3.2): the row, the
// date header, the New Chat bar and the shimmer.

/// v5's `AIAssistantChatHistoryCell` (V5C `:15-36`): one label, 12 on every side, clear, no
/// selection style, two lines (plan D3 — Android's is one). Replaceable through
/// `listItemCellClass`.
@objc(CometChatAIAssistantChatHistoryListItem)
@MainActor
open class CometChatAIAssistantChatHistoryListItem: UITableViewCell {

    @objc public static let reuseIdentifier = "CometChatAIAssistantChatHistoryListItem"

    @objc public let messageLabel = UILabel()
    /// The row on screen.
    public private(set) var entry: ChatHistoryEntry?

    public override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        messageLabel.numberOfLines = CometChatAIAssistantChatHistoryListItem.lineLimit
        messageLabel.lineBreakMode = .byTruncatingTail
        messageLabel.adjustsFontForContentSizeCategory = true
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(messageLabel)
        NSLayoutConstraint.activate([
            messageLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            messageLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
            messageLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            messageLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            messageLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 20),
        ])
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// v5's `numberOfLines`.
    @objc public static let lineLimit = 2

    /// **Override point.** Draws `entry` in the style's font and colour.
    open func configure(with entry: ChatHistoryEntry, style: AiAssistantChatHistoryStyle,
                        theme: CometChatUIKitTheme) {
        self.entry = entry
        messageLabel.text = entry.text
        messageLabel.font = style.itemTextFont ?? theme.bodyRegular
        messageLabel.textColor = style.itemTextColor ?? theme.textPrimary
        contentView.backgroundColor = style.itemBackgroundColor ?? .clear
        accessibilityIdentifier = "cometchat.aiAssistantChatHistory.row.\(entry.id)"
    }

    open override func prepareForReuse() {
        super.prepareForReuse()
        entry = nil
        messageLabel.text = nil
    }
}

/// v5's date header (V5 `:462-502`): `caption1Medium`, `textTertiary`, 12 leading, the label 8
/// above the bottom of a 28-pt header. A plain table pins it — Android's sticky header (D4).
@MainActor
final class AIAssistantChatHistoryDateHeaderView: UITableViewHeaderFooterView {
    static let reuseIdentifier = "CometChatAIAssistantChatHistoryDateHeader"
    let label = UILabel()

    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)
        label.adjustsFontForContentSizeCategory = true
        label.accessibilityTraits = .header
        label.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            label.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -12),
            label.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            label.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 4),
            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 28),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(text: String, style: AiAssistantChatHistoryStyle, theme: CometChatUIKitTheme,
                   pageColor: UIColor) {
        label.text = text
        label.font = style.dateSeparatorTextFont ?? theme.caption1Medium
        label.textColor = style.dateSeparatorTextColor ?? theme.textTertiary
        var background = UIBackgroundConfiguration.clear()
        background.backgroundColor = style.dateSeparatorBackgroundColor ?? pageColor
        backgroundConfiguration = background
    }
}

/// v5's New Chat bar (V5 `:33-56`, `:208-256`): a 1-pt `strokeDefault` line at the safe-area top,
/// then the `plus` glyph (24 pt) and "New Chat" 8 apart at (16, 12); the table starts 12 below.
/// One control, as Android's row is one tap target (C `:300-336`) — v5's invisible button over a
/// separate stack is not copied, so the style's three `newChat*` values style what is seen.
@objc(CometChatAIAssistantChatHistoryNewChatView)
@MainActor
open class CometChatAIAssistantChatHistoryNewChatView: UIControl {
    @objc public let separator = UIView()
    @objc public let iconView = UIImageView()
    @objc public let titleLabel = UILabel()

    public override init(frame: CGRect) {
        super.init(frame: frame)
        iconView.contentMode = .scaleAspectFit
        iconView.isAccessibilityElement = false
        titleLabel.text = CometChatStrings.newChatTitle
        titleLabel.adjustsFontForContentSizeCategory = true
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = CometChatStrings.newChatTitle
        accessibilityIdentifier = "cometchat.aiAssistantChatHistory.newChat"
        for v in [separator, iconView, titleLabel] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            v.isUserInteractionEnabled = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            separator.topAnchor.constraint(equalTo: topAnchor),
            separator.leadingAnchor.constraint(equalTo: leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: trailingAnchor),
            separator.heightAnchor.constraint(equalToConstant: 1),
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            iconView.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            iconView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            iconView.widthAnchor.constraint(equalToConstant: 24),
            iconView.heightAnchor.constraint(equalToConstant: 24),
            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -16),
            titleLabel.centerYAnchor.constraint(equalTo: iconView.centerYAnchor),
            titleLabel.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 8),
            titleLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -8),
        ])
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func apply(style: AiAssistantChatHistoryStyle, theme: CometChatUIKitTheme) {
        separator.backgroundColor = theme.strokeDefault
        iconView.image = (style.newChatIcon ?? UIImage(systemName: "plus"))?.withRenderingMode(.alwaysTemplate)
        iconView.tintColor = style.newChatImageTintColor ?? theme.iconTintSecondary
        titleLabel.font = style.newChatTitleFont ?? theme.buttonRegular
        titleLabel.textColor = style.newChatTextColor ?? theme.textPrimary
        backgroundColor = style.newChatBackgroundColor ?? .clear
    }
}

/// v5's shimmer (V5SH): a 22-pt capsule 60 % of the width on `background3` — **thirty** rows, the
/// View toolkit's count (K `:440`, H20), each Android's 44 pt. The pulse is bounded and stops when
/// hidden (traps.md: a looping animation keeps the app from going idle).
@objc(CometChatAIAssistantChatHistoryShimmerView)
@MainActor
open class CometChatAIAssistantChatHistoryShimmerView: UIView {

    /// The View toolkit's 30.
    @objc public var cellCount: Int = 30 { didSet { rebuild() } }

    private let rows = UIStackView()
    private var blocks: [UIView] = []
    private var color1: UIColor = .systemGray5
    private var color2: UIColor = .systemGray4

    public override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityLabel = CometChatStrings.audioLoadingAccessibility
        accessibilityIdentifier = "cometchat.aiAssistantChatHistory.shimmer"
        rows.axis = .vertical
        rows.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rows)
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            rows.leadingAnchor.constraint(equalTo: leadingAnchor),
            rows.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        rebuild()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public func apply(color1: UIColor, color2: UIColor) {
        self.color1 = color1
        self.color2 = color2
        blocks.forEach { $0.backgroundColor = color1 }
        if window != nil { startPulse() }
    }

    open override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { startPulse() } else { stopPulse() }
    }

    open override var isHidden: Bool {
        didSet { if isHidden { stopPulse() } else if window != nil { startPulse() } }
    }

    private func stopPulse() { blocks.forEach { $0.layer.removeAnimation(forKey: "cometchat.shimmer") } }

    private func startPulse() {
        guard !isHidden else { return }
        for block in blocks {
            let pulse = CABasicAnimation(keyPath: "backgroundColor")
            pulse.fromValue = color1.resolvedColor(with: traitCollection).cgColor
            pulse.toValue = color2.resolvedColor(with: traitCollection).cgColor
            pulse.duration = 0.9
            pulse.autoreverses = true
            pulse.repeatCount = 20
            block.layer.add(pulse, forKey: "cometchat.shimmer")
        }
    }

    private func rebuild() {
        rows.arrangedSubviews.forEach { $0.removeFromSuperview() }
        blocks = []
        for _ in 0..<max(cellCount, 0) { rows.addArrangedSubview(makeRow()) }
        if window != nil { startPulse() }
    }

    private func makeRow() -> UIView {
        let row = UIView()
        let bar = UIView()
        bar.backgroundColor = color1
        bar.layer.cornerRadius = 11
        bar.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(bar)
        blocks.append(bar)
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 44),
            bar.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 12),
            bar.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            bar.heightAnchor.constraint(equalToConstant: 22),
            bar.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: 0.6),
        ])
        return row
    }

    /// The bars — a test seam.
    var blocksForTesting: [UIView] { blocks }
}
