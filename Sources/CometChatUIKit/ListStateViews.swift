import UIKit
import CometChatCore

// A list's three non-list screens in UIKit, with iOS v5's metrics: v5's `StateView`, which v5's
// `CometChatListBase` draws for every list (`CometChatListBase.swift`:62-94), and its row shimmer.
// `CometChatListBase` draws these by default (WS-07 CNV-1/2); a list with its own state views
// (CallLogs) or its own copy overrides them.

/// v5's `StateView`: a 120-pt image, the title, the subtitle on up to two lines and, for the
/// error state, a 120 × 40 Retry; 20 between the blocks, two-thirds of the screen wide
/// (v5 `StateView.swift`:16–45, 109–112).
final class ListStateUIView: UIView {
    let imageView = UIImageView()
    let titleLabel = UILabel()
    let subtitleLabel = UILabel()
    let retryButton = UIButton(type: .system)
    var onRetry: (() -> Void)?

    init(showsRetry: Bool) {
        super.init(frame: .zero)
        imageView.contentMode = .scaleAspectFit
        imageView.isAccessibilityElement = false
        titleLabel.numberOfLines = 2          // the members list's error title is a sentence
        // Unbounded: Android's conversations copy has its own line break, so at two-thirds of the
        // screen it needs three lines; two cut it to "join the…" (WS-07 CNV-1).
        subtitleLabel.numberOfLines = 0
        for label in [titleLabel, subtitleLabel] {
            label.textAlignment = .center
            label.adjustsFontForContentSizeCategory = true
        }
        retryButton.setTitle(CometChatStrings.retry, for: .normal)
        retryButton.accessibilityIdentifier = "cometchat.state.retry"
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
        retryButton.isHidden = !showsRetry
        retryButton.clipsToBounds = true

        let text = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        text.axis = .vertical; text.spacing = 4; text.alignment = .fill
        let stack = UIStackView(arrangedSubviews: [imageView, text, retryButton])
        stack.axis = .vertical; stack.spacing = 20; stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            imageView.widthAnchor.constraint(equalToConstant: 120),
            imageView.heightAnchor.constraint(equalToConstant: 120),
            retryButton.widthAnchor.constraint(equalToConstant: 120),
            retryButton.heightAnchor.constraint(equalToConstant: 40),
            text.widthAnchor.constraint(equalTo: stack.widthAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func retryTapped() { onRetry?() }
}

/// v5's `GroupsShimmerView`: rows of a disc, a 160 × 22 bar and an 80 × 12 bar
/// (`GroupsShimmerView.swift`:32–59) — a 40-pt disc for the groups and users lists, 48 for the
/// conversations list (v5 `CometChatConversations.swift`:145-158). Thirty rows, as the Kotlin
/// View toolkit shows (ledger GR19).
final class ListShimmerUIView: UIView {
    static let rowCount = 30
    private var blocks: [UIView] = []

    var surface: UIColor = .systemGray5 { didSet { blocks.forEach { $0.backgroundColor = surface } } }

    private let showsSubtitle: Bool
    let avatarSize: CGFloat
    /// v5's conversations row (`CometChatConversationSimmer.swift`:39-83): a 160 × 19 title and a
    /// 210 × 12 subtitle 8 apart, and a trailing 60 × 19 bar over a 20-pt dot. Otherwise the groups row.
    let isConversationRow: Bool

    /// - Parameters:
    ///   - showsSubtitle: the 80 × 12 second bar. The users list's rows have one line.
    ///   - label: what VoiceOver says while it shows.
    ///   - identifier: the accessibility identifier.
    ///   - avatarSize: the disc's side.
    ///   - isConversationRow: v5's conversations row instead of the groups row.
    init(showsSubtitle: Bool = true, avatarSize: CGFloat = 40, isConversationRow: Bool = false,
         label: String = CometChatStrings.loadingGroups, identifier: String = "cometchat.groups.shimmer") {
        self.showsSubtitle = showsSubtitle
        self.avatarSize = avatarSize
        self.isConversationRow = isConversationRow
        super.init(frame: .zero)
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityLabel = label
        accessibilityIdentifier = identifier

        let rows = UIStackView()
        rows.axis = .vertical
        rows.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rows)
        for _ in 0..<Self.rowCount { rows.addArrangedSubview(makeRow()) }
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: topAnchor),
            rows.leadingAnchor.constraint(equalTo: leadingAnchor),
            rows.trailingAnchor.constraint(equalTo: trailingAnchor),
            // No bottom constraint: twenty rows are taller than any phone, and the view clips.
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
        if isConversationRow { return makeConversationRow() }
        let bars = UIStackView(arrangedSubviews: showsSubtitle ? [block(160, 22, radius: 11), block(80, 12, radius: 6)]
                                                               : [block(160, 22, radius: 11)])
        bars.axis = .vertical; bars.spacing = 5; bars.alignment = .leading
        let row = UIStackView(arrangedSubviews: [block(avatarSize, avatarSize, radius: avatarSize / 2), bars, UIView()])
        row.axis = .horizontal; row.spacing = 12; row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = .init(top: 12, leading: 16, bottom: 12, trailing: 16)
        return row
    }

    private func makeConversationRow() -> UIView {
        let bars = UIStackView(arrangedSubviews: [block(160, 19, radius: 8), block(210, 12, radius: 6)])
        bars.axis = .vertical; bars.spacing = 8; bars.alignment = .leading
        let tail = UIStackView(arrangedSubviews: [block(60, 19, radius: 8), block(20, 20, radius: 10)])
        tail.axis = .vertical; tail.spacing = 8; tail.alignment = .trailing
        let row = UIStackView(arrangedSubviews: [block(avatarSize, avatarSize, radius: avatarSize / 2), bars, UIView(), tail])
        row.axis = .horizontal; row.spacing = 12; row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = .init(top: 12, leading: 16, bottom: 12, trailing: 16)
        return row
    }
}

/// What a list's empty or error state says (WS-07 CNV-1/2). `CometChatListBase` draws it in a
/// `ListStateUIView`; a list overrides `emptyStateContent` / `errorStateContent` with its own.
struct ListStateContent {
    var image: UIImage?
    /// A template image's tint; nil keeps the image's own colours (v5's state art).
    var tint: UIColor?
    var title: String
    var subtitle: String
}

/// The state views' style: a list's v5 style properties of the same names, unset by default.
struct ListStateStyle {
    var titleFont: UIFont?, titleColor: UIColor?, subtitleFont: UIFont?, subtitleColor: UIColor?
    var retryTextColor: UIColor?, retryFont: UIFont?, retryBackground: UIColor?
    var retryBorderColor: UIColor?, retryBorderWidth: CGFloat = 0, retryCornerRadius: CGFloat = -1
}
