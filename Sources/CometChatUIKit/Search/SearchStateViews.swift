import UIKit
import CometChatCore

/// The empty, initial and error chrome — an icon over a title over a subtitle, with an optional
/// retry control beneath.
///
/// The geometry is the pure layer's `StateView`, number for number (40 pt light glyph, 10 pt
/// stack spacing, 32 pt horizontal padding on the subtitle, a 44 pt retry target), because the
/// two toolkits must look the same and `AppearanceParityTests` is what proves it.
@MainActor
open class SearchStateView: UIView {

    @objc public let iconView = UIImageView()
    @objc public let titleLabel = UILabel()
    @objc public let subtitleLabel = UILabel()
    /// **Plan §7a D14.** Android's built-in error view ships a real retry `MaterialButton` and
    /// behaviour follows Android, so this one is real too — and v5's six `retryButton*` style
    /// properties, dead in v5, style it.
    ///
    /// Not D6 reopening: D6 refuses an `onRetry` hook on the **custom** `errorView` slot, because
    /// the Kotlin View toolkit's `setErrorView(View)` has none. A host that installs its own error
    /// view still owns its own retry.
    @objc public let retryButton = UIButton(type: .system)

    private let stack = UIStackView()
    /// The icon, title and subtitle as **one** accessibility element.
    let textGroup = UIStackView()

    public override init(frame: CGRect) {
        super.init(frame: frame)
        iconView.contentMode = .scaleAspectFit
        iconView.setContentCompressionResistancePriority(.required, for: .vertical)
        for label in [titleLabel, subtitleLabel] {
            label.numberOfLines = 0
            label.textAlignment = .center
        }
        // The subtitle's 32 pt gutter, as the pure layer has it. A UIStackView cannot inset one
        // arranged subview, so the label carries it as a container.
        let subtitleBox = UIView()
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleBox.addSubview(subtitleLabel)
        NSLayoutConstraint.activate([
            subtitleLabel.topAnchor.constraint(equalTo: subtitleBox.topAnchor),
            subtitleLabel.bottomAnchor.constraint(equalTo: subtitleBox.bottomAnchor),
            subtitleLabel.leadingAnchor.constraint(equalTo: subtitleBox.leadingAnchor,
                                                   constant: 32),
            subtitleLabel.trailingAnchor.constraint(equalTo: subtitleBox.trailingAnchor,
                                                    constant: -32),
        ])

        retryButton.isHidden = true
        retryButton.accessibilityIdentifier = "cometchat.search.retry"
        // Titled HERE, not only in the screen's `styleRetryButton()`: a `UIButton` with no title
        // and no image is not an accessibility element at all, so a titleless button would be
        // invisible to VoiceOver — and it is the only way out of the error state.
        retryButton.setTitle(CometChatStrings.tryAgain, for: .normal)
        // Explicit, because `UIView.isAccessibilityElement` defaults to FALSE and `UIButton`
        // does not override it — a control is normally reached by hierarchy traversal instead.
        // Saying it here makes the intent readable and the test above it honest: the copy beside
        // this button is ONE combined element, and a grouping that swallowed the only way out of
        // the error state is the defect this guards against.
        retryButton.isAccessibilityElement = true

        // ONE element for the copy, the retry button beside it — as the pure layer's
        // `.accessibilityElement(children: .combine)` plus its separate button. VoiceOver reads
        // "No results, Try a different search" and then finds the one way out of the state,
        // rather than stopping on an icon and two labels.
        textGroup.axis = .vertical
        textGroup.spacing = 10
        textGroup.alignment = .center
        textGroup.isAccessibilityElement = true
        for item in [iconView, titleLabel, subtitleBox] {
            textGroup.addArrangedSubview(item)
        }
        for label in [titleLabel, subtitleLabel] { label.isAccessibilityElement = false }
        iconView.isAccessibilityElement = false

        stack.axis = .vertical
        stack.spacing = 10
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        for item in [textGroup, retryButton] {
            stack.addArrangedSubview(item)
        }
        // The pure state view's retry button takes 4 pt more above it than the copy's spacing.
        stack.setCustomSpacing(14, after: textGroup)
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            // The only interactive control in the error state. If it is hard to hit, the state
            // has no way out.
            retryButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            retryButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 44),
        ])
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("not used") }

    /// One call does the whole chrome, so a state cannot be half-applied.
    func configure(icon: UIImage?, title: String?, subtitle: String?,
                   titleColor: UIColor, titleFont: UIFont,
                   subtitleColor: UIColor, subtitleFont: UIFont,
                   iconTint: UIColor, retry: (() -> Void)?) {
        iconView.image = icon
        iconView.tintColor = iconTint
        iconView.isHidden = icon == nil
        titleLabel.text = title
        titleLabel.textColor = titleColor
        titleLabel.font = titleFont
        titleLabel.isHidden = (title ?? "").isEmpty
        subtitleLabel.text = subtitle
        subtitleLabel.textColor = subtitleColor
        subtitleLabel.font = subtitleFont
        subtitleLabel.superview?.isHidden = (subtitle ?? "").isEmpty
        textGroup.accessibilityLabel = [title, subtitle].compactMap { $0 }
            .filter { !$0.isEmpty }.joined(separator: ", ")
        setRetry(retry)
    }

    private var retryAction: (() -> Void)?

    private func setRetry(_ action: (() -> Void)?) {
        retryAction = action
        retryButton.isHidden = action == nil
        retryButton.removeTarget(self, action: nil, for: .touchUpInside)
        guard action != nil else { return }
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
    }

    @objc private func retryTapped() { retryAction?() }

    /// The default glyph, sized as the pure layer sizes it: 40 pt, light.
    static func icon(_ name: String) -> UIImage? {
        UIImage(systemName: name,
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 40, weight: .light))
    }
}

/// v5's loading chrome, carried for source compatibility — `SearchShimmerView`, **20 rows**.
///
/// Loading is appearance and appearance is v5's: the Kotlin View toolkit hardcodes 10 and this is
/// the one place its number loses. The pure layer's `SearchShimmer` draws the same 20.
///
/// > Deviation from [surface.md](../../../plans/ios-uikit-v6-search/surface.md) §5.9, which types
/// > this `SearchShimmerView: CometChatShimmerView`: **v6's UIKit toolkit has no
/// > `CometChatShimmerView`** — each component ships its own (`MessageListShimmerView`,
/// > `StickerKeyboardShimmerView`), so there is no base class to inherit. The eight members
/// > survive on a `UIView`, which is what a v5 subclass actually touches.
@MainActor
open class SearchShimmerView: UIView, UITableViewDataSource {

    /// v5's count. Settable, as v5 has it.
    @objc open var cellCount: Int = SearchUIKitMetrics.shimmerRowCount {
        didSet { tableView.reloadData() }
    }

    @objc public let tableView = UITableView(frame: .zero, style: .plain)
    private var theme = CometChatUIKitTheme.shared

    public override init(frame: CGRect) {
        super.init(frame: frame)
        buildUI()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("not used") }

    public convenience init(theme: CometChatUIKitTheme) {
        self.init(frame: .zero)
        self.theme = theme
        tableView.reloadData()
    }

    /// v5's `buildUI()` — an `open` hook a v5 subclass may already override.
    @objc open func buildUI() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.separatorStyle = .none
        tableView.backgroundColor = .clear
        tableView.isScrollEnabled = false
        tableView.allowsSelection = false
        tableView.dataSource = self
        tableView.register(SearchShimmerCell.self,
                           forCellReuseIdentifier: SearchShimmerCell.reuseID)
        // The shimmer stands in for the list, so it must not be announced row by row.
        tableView.isAccessibilityElement = false
        tableView.accessibilityElementsHidden = true
        addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: topAnchor),
            tableView.leadingAnchor.constraint(equalTo: leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @objc open func startShimmer() {
        for cell in tableView.visibleCells { (cell as? SearchShimmerCell)?.startPulse() }
    }

    @objc open func stopShimmer() {
        for cell in tableView.visibleCells { (cell as? SearchShimmerCell)?.stopPulse() }
    }

    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        cellCount
    }

    open func tableView(_ tableView: UITableView,
                        cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: SearchShimmerCell.reuseID,
                                                 for: indexPath)
        (cell as? SearchShimmerCell)?.apply(theme: theme)
        return cell
    }
}

/// One shimmer row, v5's geometry: a 48 pt avatar, a 160 × 19 title bar over a 210 × 12 subtitle,
/// and a 60 × 19 tail over a 20 × 20 dot.
@MainActor
final class SearchShimmerCell: UITableViewCell {
    static let reuseID = "cometchat.search.shimmer"

    private let avatar = UIView()
    private let title = UIView()
    private let subtitle = UIView()
    private let tail = UIView()
    private let dot = UIView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none
        let texts = UIStackView(arrangedSubviews: [title, subtitle])
        texts.axis = .vertical
        texts.spacing = 6
        texts.alignment = .leading
        let trailing = UIStackView(arrangedSubviews: [tail, dot])
        trailing.axis = .vertical
        trailing.spacing = 8
        trailing.alignment = .trailing
        let row = UIStackView(arrangedSubviews: [avatar, texts, UIView(), trailing])
        row.axis = .horizontal
        row.spacing = 12
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
            row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
        ])
        size(avatar, 48, 48, radius: 24)
        size(title, 160, 19, radius: 4)
        size(subtitle, 210, 12, radius: 4)
        size(tail, 60, 19, radius: 4)
        size(dot, 20, 20, radius: 10)
        isAccessibilityElement = false
        accessibilityElementsHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    private func size(_ view: UIView, _ width: CGFloat, _ height: CGFloat, radius: CGFloat) {
        view.translatesAutoresizingMaskIntoConstraints = false
        view.layer.cornerRadius = radius
        NSLayoutConstraint.activate([
            view.widthAnchor.constraint(equalToConstant: width),
            view.heightAnchor.constraint(equalToConstant: height),
        ])
    }

    func apply(theme: CometChatUIKitTheme) {
        for bar in [avatar, title, subtitle, tail, dot] {
            bar.backgroundColor = theme.background3
        }
        // Here, not only in `startShimmer()`: that one walks `visibleCells`, and on the frame the
        // shimmer is installed the table has not laid out yet, so it would find none and nothing
        // would pulse the first time the state was shown.
        startPulse()
    }

    func startPulse() {
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 1
        pulse.toValue = 0.35
        pulse.duration = 0.8
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        for bar in [avatar, title, subtitle, tail, dot] {
            bar.layer.add(pulse, forKey: "shimmer")
        }
    }

    func stopPulse() {
        for bar in [avatar, title, subtitle, tail, dot] {
            bar.layer.removeAnimation(forKey: "shimmer")
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        startPulse()
    }
}
