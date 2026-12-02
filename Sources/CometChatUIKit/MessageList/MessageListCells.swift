import UIKit
import CometChatCore

// The list's non-message rows: the date between days and the "New" separator — Core's
// `MessageListEntry.dateSeparator` / `.unreadSeparator`, placed by `MessageListEntries.build`. The
// Kotlin toolkit draws both as item decorations (`StickyHeaderDecoration`,
// `NewMessageIndicatorDecoration`, `…kotlin…/CometChatMessageList.kt:1040-1058`); here they are
// rows, as the entries are, in v5's look.

/// v5's `CometChatDate` pill (`DateStyle.swift:13-18`): `textPrimary` Caption1 medium on
/// `background2`, a 1 pt `strokeDark` border, corner r1, padded p1 / p2, centred in v5's 40 pt
/// section footer (`CometChatMessageList.swift:1571-1595`) — a minimum, so Dynamic Type grows it.
/// On the glass path the pill is Liquid Glass instead, and the style's fill and border are not
/// drawn — the pill floats over the rows, so it is chrome and follows Core's one gate
/// (`GlassRendering.isMaterial`: the `.glass` path, iOS 26+, Reduce Transparency off), as the pure
/// list's `DateSeparatorView` already does (`MessageListSeparators.swift:40`). The radius, the
/// insets and the 40-pt minimum are unchanged on both paths.
@MainActor
final class DateSeparatorPill: UIView {
    let label = PaddedLabel()
    /// The pill's Liquid Glass, behind the label and hidden on every other path. Kept rather than
    /// rebuilt per `configure`, since the sticky pill and every row reuse one view.
    let glassView = UIVisualEffectView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.insets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        label.textAlignment = .center
        label.numberOfLines = 0
        label.clipsToBounds = true
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        glassView.translatesAutoresizingMaskIntoConstraints = false
        glassView.isUserInteractionEnabled = false
        glassView.isHidden = true
        insertSubview(glassView, belowSubview: label)
        NSLayoutConstraint.activate([
            glassView.leadingAnchor.constraint(equalTo: label.leadingAnchor),
            glassView.trailingAnchor.constraint(equalTo: label.trailingAnchor),
            glassView.topAnchor.constraint(equalTo: label.topAnchor),
            glassView.bottomAnchor.constraint(equalTo: label.bottomAnchor),
        ])
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16),
            label.topAnchor.constraint(greaterThanOrEqualTo: topAnchor),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 40),
        ])
        isAccessibilityElement = true
        accessibilityTraits = .header
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ text: String, style s: CometChatDateSeparatorStyle, theme t: CometChatUIKitTheme,
                   reduceTransparency: Bool = UIAccessibility.isReduceTransparencyEnabled) {
        label.text = text
        label.font = s.textFont ?? t.caption1Medium
        label.textColor = s.textColor ?? t.textPrimary
        let radius = s.cornerRadius >= 0 ? s.cornerRadius : 4                             // r1
        let material = GlassRendering.isMaterial(renderPath: t.renderPath,
                                                 reduceTransparency: reduceTransparency)
        if material, #available(iOS 26.0, *) {
            glassView.effect = UIGlassEffect(style: .regular)
            glassView.isHidden = false
            glassView.layer.cornerRadius = radius
            glassView.clipsToBounds = true
            label.backgroundColor = .clear
            label.layer.borderColor = UIColor.clear.cgColor
        } else {
            glassView.effect = nil
            glassView.isHidden = true
            label.backgroundColor = s.backgroundColor ?? t.background2
            label.layer.borderColor = (s.borderColor ?? t.strokeDark).resolvedColor(with: traitCollection).cgColor
        }
        label.layer.borderWidth = s.borderWidth >= 0 ? s.borderWidth : 1
        label.layer.cornerRadius = radius
        accessibilityLabel = CometChatStrings.dateSeparatorAccessibilityLabel(text)
    }

    /// Whether the pill is Liquid Glass right now. For tests.
    var isMaterial: Bool { !glassView.isHidden }
}

@MainActor
final class DateSeparatorCell: UITableViewCell {
    static let identifier = "CometChatDateSeparatorCell"
    let pill = DateSeparatorPill()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none
        contentView.cometChatEmbed(pill)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// The "New" separator before the first unread message — v5's `UnreadMessageSeparatorCell`
/// (`UnreadMessageSeparatorCell.swift:35-52`): line · label · line, 8 apart, inset p4 at the sides and
/// 8 above and below; the label and lines in `error`, Caption1 medium (`MessageListStyle.swift:62-66`).
@objc(CometChatUnreadMessageSeparatorCell)
@MainActor
public final class UnreadMessageSeparatorCell: UITableViewCell {
    static let identifier = "CometChatUnreadMessageSeparatorCell"
    let label = UILabel()
    private let leftLine = UIView()
    private let rightLine = UIView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none
        label.text = CometChatStrings.newMessagesSeparator
        label.setContentHuggingPriority(.required, for: .horizontal)
        label.setContentCompressionResistancePriority(.required, for: .horizontal)
        let row = UIStackView(arrangedSubviews: [leftLine, label, rightLine])
        row.spacing = 8
        row.alignment = .center
        contentView.cometChatEmbed(row, insets: UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16))
        NSLayoutConstraint.activate([
            leftLine.heightAnchor.constraint(equalToConstant: 1),
            rightLine.heightAnchor.constraint(equalToConstant: 1),
            leftLine.widthAnchor.constraint(equalTo: rightLine.widthAnchor),
        ])
        isAccessibilityElement = true
        accessibilityLabel = CometChatStrings.newMessagesSeparatorAccessibilityLabel
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(style s: CometChatUnreadSeparatorStyle, theme t: CometChatUIKitTheme) {
        label.font = s.textFont ?? t.caption1Medium
        label.textColor = s.textColor ?? t.error
        leftLine.backgroundColor = s.lineColor ?? t.error
        rightLine.backgroundColor = s.lineColor ?? t.error
    }
}

/// The loading state — Android's `CometChatMessageListShimmer` bubbles alternating sides
/// (`cometchat_shimmer_message_list.xml`), drawn as the pure list draws it.
@MainActor
final class MessageListShimmerView: UIView {
    private let rows: [(outgoing: Bool, width: CGFloat, height: CGFloat)] = [
        (false, 220, 56), (true, 180, 40), (false, 260, 72), (true, 140, 40),
        (false, 200, 40), (true, 240, 56), (false, 160, 40), (true, 210, 72),
    ]
    private var bars: [UIView] = []

    init(theme t: CometChatUIKitTheme) {
        super.init(frame: .zero)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 8
        stack.alignment = .fill
        for row in rows {
            let bar = UIView()
            bar.backgroundColor = t.neutral300
            bar.layer.cornerRadius = 12
            bar.translatesAutoresizingMaskIntoConstraints = false
            let line = UIView()
            line.addSubview(bar)
            NSLayoutConstraint.activate([
                bar.widthAnchor.constraint(equalToConstant: row.width),
                bar.heightAnchor.constraint(equalToConstant: row.height),
                bar.topAnchor.constraint(equalTo: line.topAnchor), bar.bottomAnchor.constraint(equalTo: line.bottomAnchor),
                row.outgoing ? bar.trailingAnchor.constraint(equalTo: line.trailingAnchor)
                             : bar.leadingAnchor.constraint(equalTo: line.leadingAnchor),
            ])
            stack.addArrangedSubview(line)
            bars.append(bar)
        }
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            stack.topAnchor.constraint(greaterThanOrEqualTo: topAnchor),
        ])
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityLabel = CometChatStrings.loadingMessages
        accessibilityIdentifier = "cometchat.messageList.loading"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 1
        pulse.toValue = 0.4
        pulse.duration = 0.8
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        bars.forEach { $0.layer.add(pulse, forKey: "shimmer") }
    }
}

/// The empty and error states — v5's `StateView` (`showEmptyView` / `showErrorView`,
/// `CometChatMessageList.swift:873-895`): a title over a subtitle, centred.
@MainActor
final class MessageListStateView: UIView {
    let titleLabel = UILabel()
    let subtitleLabel = UILabel()
    /// An agent chat's suggested messages under the greeting (Kotlin `updateAISuggestedMessagesView`,
    /// `:2695-2710`).
    let suggestions = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        suggestions.axis = .vertical
        suggestions.spacing = 8
        suggestions.alignment = .center
        suggestions.isHidden = true
        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, suggestions])
        stack.setCustomSpacing(16, after: subtitleLabel)
        stack.axis = .vertical
        stack.spacing = 4
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16),
        ])
        for l in [titleLabel, subtitleLabel] {
            l.numberOfLines = 0
            l.textAlignment = .center
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// The new-message indicator's button. Its Liquid Glass sits **behind** it rather than inside it,
/// because `UIButton` owns its own subview order — it re-inserts `imageView` as it lays out, so a
/// glass view added at index 0 ends up over the chevron. A backing view outside the button needs
/// one thing the button cannot give for free: it must disappear with the button, which is hidden
/// from three places (`CometChatMessageList+Table.swift:560`, `:568`,
/// `CometChatMessageList+API.swift:470`). So the button carries it.
@MainActor
final class MessageListIndicatorButton: UIButton {
    /// The glass behind the button.
    weak var backingView: UIView?
    /// Whether the backing view is wanted at all — `GlassRendering`'s answer, which
    /// ``CometChatMessageList/applyNewMessageIndicatorChrome(reduceTransparency:)`` sets.
    var backingIsMaterial = false {
        didSet { syncBackingView() }
    }

    override var isHidden: Bool {
        didSet { syncBackingView() }
    }

    private func syncBackingView() {
        backingView?.isHidden = isHidden || !backingIsMaterial
    }
}
