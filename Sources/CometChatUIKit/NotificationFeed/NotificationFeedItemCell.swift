import UIKit
import CometChatCore
import CometChatCardsSwift

/// One feed item — v5's `NotificationFeedItemCell` (V5C) with Android's line above the card
/// (KA `:146-200`): the category on the left and the time on the right, 24 pt, insets 16; then the
/// card, inset 8 / 16 / 16 / 8 (v5's section header and cell, as one row).
///
/// Real reuse: the renderer is kept while the schema is unchanged, and dropped in
/// ``prepareForReuse()`` with its size observer and callbacks (traps.md).
@objc(NotificationFeedItemCell)
@MainActor
open class NotificationFeedItemCell: UITableViewCell {

    @objc public static let identifier = "NotificationFeedItemCell"

    @objc public let categoryLabel = UILabel()
    @objc public let timeLabel = UILabel()
    @objc public let cardContainer = UIView()
    @objc public let fallbackLabel = UILabel()
    /// The renderer, while the row shows a card.
    public private(set) var cardView: CometChatCardView?
    /// The item on the row.
    public private(set) var item: ChatNotificationFeedItem?

    /// A card button — the renderer's event.
    var onCardAction: ((CometChatCardActionEvent) -> Void)?
    /// The card changed height (an accordion) — the table re-measures.
    var onContentSizeChanged: (() -> Void)?

    private var currentCardJSON: String?
    private var sizeObserver: NSObjectProtocol?

    public override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        if #available(iOS 26, *) { backgroundConfiguration = .clear() }

        for label in [categoryLabel, timeLabel] {
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 1
        }
        categoryLabel.accessibilityIdentifier = "cometchat.notificationFeed.category"
        timeLabel.accessibilityIdentifier = "cometchat.notificationFeed.time"
        timeLabel.textAlignment = .natural
        timeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        timeLabel.setContentHuggingPriority(.required, for: .horizontal)
        fallbackLabel.numberOfLines = 0
        fallbackLabel.adjustsFontForContentSizeCategory = true
        fallbackLabel.accessibilityIdentifier = "cometchat.notificationFeed.fallback"

        let line = UIStackView(arrangedSubviews: [categoryLabel, UIView(), timeLabel])
        line.axis = .horizontal
        line.spacing = 8
        line.alignment = .center
        line.translatesAutoresizingMaskIntoConstraints = false
        cardContainer.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(line)
        contentView.addSubview(cardContainer)
        NSLayoutConstraint.activate([
            line.topAnchor.constraint(equalTo: contentView.topAnchor),
            line.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            line.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            line.heightAnchor.constraint(greaterThanOrEqualToConstant: 24),
            cardContainer.topAnchor.constraint(equalTo: line.bottomAnchor, constant: 8),
            cardContainer.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            cardContainer.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            cardContainer.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
        ])
        accessibilityIdentifier = "cometchat.notificationFeed.item"
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    isolated deinit {
        if let sizeObserver { NotificationCenter.default.removeObserver(sizeObserver) }
    }

    /// The row for `item`: the line (the category dropped under an active chip), then the card or
    /// Android's fallback (CI `:130-135`).
    open func configure(with item: ChatNotificationFeedItem, activeCategory: String?, timeText: String?,
                        style: NotificationFeedStyle, theme: CometChatUIKitTheme,
                        cardThemeMode: CometChatCardThemeMode = .auto) {
        self.item = item
        categoryLabel.text = item.showsCategory(activeCategory: activeCategory) ? item.category : nil
        categoryLabel.isHidden = categoryLabel.text == nil
        categoryLabel.font = style.timestampHeaderFont ?? theme.caption1Regular
        categoryLabel.textColor = style.timestampHeaderTextColor ?? theme.textSecondary
        timeLabel.text = timeText
        timeLabel.isHidden = timeText == nil
        timeLabel.font = style.timestampValueFont ?? theme.caption1Regular
        timeLabel.textColor = style.timestampValueColor ?? theme.textSecondary

        cardContainer.backgroundColor = style.cardBackgroundColor ?? .clear
        cardContainer.layer.borderColor = (style.cardBorderColor ?? .clear).cgColor
        cardContainer.layer.borderWidth = style.cardBorderWidth
        cardContainer.layer.cornerRadius = style.cardBorderRadius
        cardContainer.clipsToBounds = style.cardBorderRadius > 0

        accessibilityLabel = CometChatStrings.a11yNotificationFrom(item.category)
        accessibilityIdentifier = "cometchat.notificationFeed.item.\(item.id)"

        if item.cardJSON.isEmpty {
            showFallback(theme: theme)
        } else {
            showCard(item.cardJSON, style: style, mode: cardThemeMode)
        }
    }

    private func showFallback(theme: CometChatUIKitTheme) {
        dropCard()
        fallbackLabel.text = CometChatStrings.notificationFeedUnableToDisplay
        fallbackLabel.font = theme.bodyRegular
        fallbackLabel.textColor = theme.textSecondary
        guard fallbackLabel.superview == nil else { return }
        fallbackLabel.translatesAutoresizingMaskIntoConstraints = false
        cardContainer.addSubview(fallbackLabel)
        NSLayoutConstraint.activate([
            fallbackLabel.topAnchor.constraint(equalTo: cardContainer.topAnchor, constant: 24),
            fallbackLabel.bottomAnchor.constraint(equalTo: cardContainer.bottomAnchor, constant: -24),
            fallbackLabel.leadingAnchor.constraint(equalTo: cardContainer.leadingAnchor, constant: 16),
            fallbackLabel.trailingAnchor.constraint(equalTo: cardContainer.trailingAnchor, constant: -16),
        ])
    }

    /// Theme mode, then the callback, then the schema — assigning the schema renders (V5C `:100-121`).
    private func showCard(_ json: String, style: NotificationFeedStyle, mode: CometChatCardThemeMode) {
        fallbackLabel.removeFromSuperview()
        let view: CometChatCardView
        if let cardView, currentCardJSON == json {
            view = cardView
        } else {
            dropCard()
            view = CometChatCardView(frame: .zero)
            view.translatesAutoresizingMaskIntoConstraints = false
            cardContainer.addSubview(view)
            NSLayoutConstraint.activate([
                view.topAnchor.constraint(equalTo: cardContainer.topAnchor),
                view.bottomAnchor.constraint(equalTo: cardContainer.bottomAnchor),
                view.leadingAnchor.constraint(equalTo: cardContainer.leadingAnchor),
                view.trailingAnchor.constraint(equalTo: cardContainer.trailingAnchor),
            ])
            sizeObserver = NotificationCenter.default.addObserver(
                forName: CometChatCardView.contentSizeDidChangeNotification, object: view, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.onContentSizeChanged?() }
            }
            cardView = view
        }
        if view.themeMode != mode { view.themeMode = mode }
        view.themeOverride = style.cardThemeOverride
        // Nothing in cards-sdk-ios promises the queue it calls back on, so the event hops to the
        // main actor rather than assuming it; the box carries it across (one event, read once).
        view.actionCallback = { [weak self] event in
            let box = SDKBox(event)
            Task { @MainActor in self?.onCardAction?(box.value) }
        }
        if currentCardJSON != json {
            currentCardJSON = json
            view.cardJson = json
        }
    }

    private func dropCard() {
        if let sizeObserver { NotificationCenter.default.removeObserver(sizeObserver) }
        sizeObserver = nil
        cardView?.removeFromSuperview()
        cardView = nil
        currentCardJSON = nil
    }

    open override func prepareForReuse() {
        super.prepareForReuse()
        dropCard()
        fallbackLabel.removeFromSuperview()
        onCardAction = nil
        onContentSizeChanged = nil
        item = nil
    }
}
