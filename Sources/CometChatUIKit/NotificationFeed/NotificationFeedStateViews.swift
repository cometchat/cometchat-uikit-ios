import UIKit
import CometChatCore

// The feed's empty, error, loading and pagination views — the states Android's, the looks v5's
// (NF-D8, NF-D9), the pagination error Android's (NF-D10).

/// v5's `StateView` with the `nothingHere` art (V5F `:117-127`): 120 pt, the title, the subtitle,
/// centred, 20 between the blocks — and, for the error, Android's Retry (CS `:98-118`) in v5's
/// retry-button look (V5S `:28-33`).
@objc(NotificationFeedStateView)
@MainActor
open class NotificationFeedStateView: UIView {
    @objc public let iconView = UIImageView(image: CometChatAsset.nothingHere.uiImage)
    @objc public let titleLabel = UILabel()
    @objc public let subtitleLabel = UILabel()
    @objc public let retryButton = UIButton(type: .system)

    public override init(frame: CGRect) {
        super.init(frame: frame)
        iconView.contentMode = .scaleAspectFit
        iconView.isAccessibilityElement = false
        titleLabel.accessibilityTraits = .header
        for label in [titleLabel, subtitleLabel] {
            label.textAlignment = .center
            label.numberOfLines = 0
            label.adjustsFontForContentSizeCategory = true
        }
        retryButton.setTitle(CometChatStrings.retry, for: .normal)
        retryButton.contentEdgeInsetsForRetry()
        retryButton.isHidden = true
        retryButton.accessibilityIdentifier = "cometchat.notificationFeed.retry"
        let text = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        text.axis = .vertical; text.spacing = 4; text.alignment = .fill
        let stack = UIStackView(arrangedSubviews: [iconView, text, retryButton])
        stack.axis = .vertical; stack.spacing = 20; stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 120),
            iconView.heightAnchor.constraint(equalToConstant: 120),
            text.widthAnchor.constraint(equalTo: stack.widthAnchor),
            retryButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}

private extension UIButton {
    func contentEdgeInsetsForRetry() {
        var config = UIButton.Configuration.plain()
        config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 32, bottom: 12, trailing: 32)
        configuration = config
    }
}

/// v5's `NotificationFeedShimmerView` (V5SH): ``cellCount`` cards (4), each 158 pt in a 174-pt
/// row — a title, a subtitle and a description bar and two button bars, on a rounded card. Static:
/// a looping animation keeps XCUITest from going idle (traps.md).
@objc(NotificationFeedShimmerView)
@MainActor
open class NotificationFeedShimmerView: UIView {

    /// v5's count, settable as v5's is.
    @objc public var cellCount: Int = 4 { didSet { rebuild() } }
    private let stack = UIStackView()
    private var cardColor = UIColor.white, borderColor = UIColor.lightGray, barColor = UIColor.lightGray

    public override init(frame: CGRect) {
        super.init(frame: frame)
        stack.axis = .vertical
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityLabel = CometChatStrings.a11yLoadingNotifications
        accessibilityIdentifier = "cometchat.notificationFeed.shimmer"
        rebuild()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The card, its border and the bars.
    func apply(card: UIColor, border: UIColor, bar: UIColor) {
        cardColor = card; borderColor = border; barColor = bar
        rebuild()
    }

    private func rebuild() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for _ in 0..<max(cellCount, 0) { stack.addArrangedSubview(makeRow()) }
    }

    private func makeRow() -> UIView {
        let row = UIView()
        let card = UIView()
        card.backgroundColor = cardColor
        card.layer.cornerRadius = 12
        card.layer.borderWidth = 1
        card.layer.borderColor = borderColor.cgColor
        card.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(card)
        let title = bar(160, 16, 4), subtitle = bar(100, 14, 4), description = bar(nil, 12, 4)
        let first = bar(100, 32, 6), second = bar(80, 32, 6)
        [title, subtitle, description, first, second].forEach(card.addSubview)
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 174),
            card.topAnchor.constraint(equalTo: row.topAnchor, constant: 8),
            card.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -8),
            card.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
            title.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            title.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            subtitle.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 8),
            subtitle.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            description.topAnchor.constraint(equalTo: subtitle.bottomAnchor, constant: 8),
            description.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            description.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -40),
            first.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            first.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            second.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            second.leadingAnchor.constraint(equalTo: first.trailingAnchor, constant: 8),
        ])
        return row
    }

    private func bar(_ width: CGFloat?, _ height: CGFloat, _ radius: CGFloat) -> UIView {
        let view = UIView()
        view.backgroundColor = barColor
        view.layer.cornerRadius = radius
        view.translatesAutoresizingMaskIntoConstraints = false
        view.heightAnchor.constraint(equalToConstant: height).isActive = true
        if let width { view.widthAnchor.constraint(equalToConstant: width).isActive = true }
        return view
    }
}

/// The table's footer (CL `:84-156`): v5's footer spinner while a page loads; Android's "Couldn't
/// load more · Tap to retry" when one failed.
@MainActor
final class NotificationFeedFooterView: UIView {
    let spinner = UIActivityIndicatorView(style: .medium)
    let retryControl = UIControl()
    let iconView = UIImageView(image: UIImage(systemName: "arrow.clockwise"))
    let messageLabel = UILabel()
    let retryLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.accessibilityIdentifier = "cometchat.notificationFeed.loadingMore"
        messageLabel.text = CometChatStrings.notificationFeedLoadMoreFailed
        retryLabel.text = CometChatStrings.notificationFeedTapToRetry
        for label in [messageLabel, retryLabel] {
            label.textAlignment = .center
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 0
        }
        iconView.contentMode = .scaleAspectFit
        let stack = UIStackView(arrangedSubviews: [iconView, messageLabel, retryLabel])
        stack.axis = .vertical; stack.alignment = .center; stack.spacing = 4
        stack.setCustomSpacing(12, after: iconView)
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        retryControl.translatesAutoresizingMaskIntoConstraints = false
        retryControl.addSubview(stack)
        retryControl.isAccessibilityElement = true
        retryControl.accessibilityTraits = .button
        retryControl.accessibilityLabel = "\(CometChatStrings.notificationFeedLoadMoreFailed), \(CometChatStrings.notificationFeedTapToRetry)"
        retryControl.accessibilityIdentifier = "cometchat.notificationFeed.paginationRetry"
        addSubview(spinner)
        addSubview(retryControl)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: centerYAnchor),
            retryControl.topAnchor.constraint(equalTo: topAnchor),
            retryControl.bottomAnchor.constraint(equalTo: bottomAnchor),
            retryControl.leadingAnchor.constraint(equalTo: leadingAnchor),
            retryControl.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.centerXAnchor.constraint(equalTo: retryControl.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: retryControl.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 24),
            iconView.heightAnchor.constraint(equalToConstant: 24),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Shows the spinner, the retry, or neither.
    func show(loading: Bool, error: Bool, theme: CometChatUIKitTheme) {
        spinner.isHidden = !loading
        if loading { spinner.startAnimating() } else { spinner.stopAnimating() }
        retryControl.isHidden = loading || !error
        iconView.tintColor = theme.error
        messageLabel.font = theme.bodyRegular
        messageLabel.textColor = theme.textSecondary
        retryLabel.font = theme.bodyRegular
        retryLabel.textColor = theme.primary
    }
}
