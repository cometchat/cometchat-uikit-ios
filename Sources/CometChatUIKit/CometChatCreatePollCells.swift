import UIKit
import CometChatCore

/// A `UITextView` with a placeholder — the View toolkit's inputs are
/// multi-line `EditText`s (`cometchat_create_poll.xml:75`,
/// `cometchat_polls_option.xml:23`), where v5's were single-line fields.
final class CreatePollTextView: UITextView {

    let placeholderLabel = UILabel()
    /// How often focus was requested — the form's "focus the question at once"
    /// is observable in tests that have no window scene to take it.
    private(set) var focusRequests = 0

    override init(frame: CGRect, textContainer: NSTextContainer?) {
        super.init(frame: frame, textContainer: textContainer)
        isScrollEnabled = false
        backgroundColor = .clear
        // `self.`: inside this initialiser `textContainer` is the (nil) parameter, and the
        // text drew 5 pt further in than v5's field (appearance spec 20.5).
        self.textContainer.lineFragmentPadding = 0
        textContainerInset = .zero
        adjustsFontForContentSizeCategory = true
        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        placeholderLabel.numberOfLines = 0
        placeholderLabel.adjustsFontForContentSizeCategory = true
        placeholderLabel.isAccessibilityElement = false
        addSubview(placeholderLabel)
        // Pinned to the visible frame, where typed text starts: a scroll view's own edge anchors
        // are its content area's, whose leading edge in right to left is not the frame's right
        // edge, so the placeholder drew left of the field (ENG-57920).
        NSLayoutConstraint.activate([
            placeholderLabel.topAnchor.constraint(equalTo: frameLayoutGuide.topAnchor),
            placeholderLabel.leadingAnchor.constraint(equalTo: frameLayoutGuide.leadingAnchor),
            placeholderLabel.widthAnchor.constraint(equalTo: frameLayoutGuide.widthAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func becomeFirstResponder() -> Bool {
        focusRequests += 1
        return super.becomeFirstResponder()
    }

    override var text: String! {
        didSet { refreshPlaceholder() }
    }

    func refreshPlaceholder() {
        placeholderLabel.isHidden = !(text ?? "").isEmpty
    }
}

/// v5's question cell (`CometChatCreatePollQuestions.swift`): a box filling the
/// row, the input inset 16 × 8 inside it, filled with v5's `background3`
/// (appearance spec 20.2).
final class CometChatCreatePollQuestionCell: UITableViewCell {

    static let reuseIdentifier = "CometChatCreatePollQuestions"

    let containerView = UIView()
    let question = CreatePollTextView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        containerView.translatesAutoresizingMaskIntoConstraints = false
        question.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(containerView)
        containerView.addSubview(question)
        NSLayoutConstraint.activate([
            containerView.topAnchor.constraint(equalTo: contentView.topAnchor),
            containerView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            containerView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            containerView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            // v5: exactly 44; at least 44 here, because the input grows.
            containerView.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            question.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 16),
            // Centred in the box as v5's field was; the box grows with the text.
            question.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            question.topAnchor.constraint(greaterThanOrEqualTo: containerView.topAnchor, constant: 8),
            question.bottomAnchor.constraint(lessThanOrEqualTo: containerView.bottomAnchor, constant: -8),
            question.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -16),
        ])
        let snug = containerView.heightAnchor.constraint(equalToConstant: 44)
        snug.priority = UILayoutPriority(200)
        snug.isActive = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        // iOS 26's inset-grouped table rounds its sections 26 pt — a capsule round the 44-pt
        // box. The box keeps its own radius (appearance spec 20.2, 20.5): the row clips no more.
        if #available(iOS 26, *) {
            cornerConfiguration = .uniformCorners(radius: .fixed(Double(containerView.layer.cornerRadius)))
        }
    }
}

/// v5's option cell (`CometChatCreatePollOptions.swift`) without its delete ✕:
/// the drag handle on the **left**, then the input box. The handle shows only
/// while the row has text — `length > 0`, untrimmed (CPA:149-150, 198) — but its
/// 24-pt slot stays, as v5's always-shown handle and the SwiftUI toolkit keep it, so
/// the text does not jump when the first character is typed (appearance spec 20.5).
final class CometChatCreatePollOptionCell: UITableViewCell {

    static let reuseIdentifier = "CometChatCreatePollOptions"

    let containerView = UIView()
    let option = CreatePollTextView()
    let reorderButton = UIButton(type: .custom)
    /// The handle's 24-pt place in the row, kept while the handle is hidden.
    let handleSlot = UIView()
    /// v5's hairline between two options, on top of every row but the first (appearance spec
    /// 20.5). The table's own separators are off: iOS 26 draws them 1 pt thick and adds that
    /// point to every row, where v5's hairline is one pixel under a 48-pt row.
    let divider = UIView()
    /// Whether ``divider`` shows — every row but the first. The row grows by the hairline.
    var showsDivider = false {
        didSet { if showsDivider != oldValue { updateDivider() } }
    }
    /// Where ``divider`` starts: the table's `separatorInset.left`.
    var dividerInset: CGFloat {
        get { dividerLeading.constant }
        set { dividerLeading.constant = newValue }
    }
    private lazy var dividerLeading = divider.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16)
    private lazy var dividerHeight = divider.heightAnchor.constraint(equalToConstant: 0)
    lazy var optionStack = UIStackView(arrangedSubviews: [handleSlot, containerView])

    /// `PollOptionsAdapter.OptionViewHolder.isAddOperationPending` (CPA:132):
    /// set on every bind, cleared once this row has added one. A row adds at
    /// most one row between binds.
    var isAddOperationPending = false

    /// v5 rounds each option cell (V5P:568). An inset-grouped table resets a
    /// cell's corner radius at layout, so it is re-applied after it.
    var boxCornerRadius: CGFloat = 8 {
        didSet { setNeedsLayout() }
    }
    /// The corners the radius applies to: the options are one card, as v5's inset-grouped
    /// section draws them — the first row's top and the last row's bottom only, no notch where
    /// two rows meet (appearance spec 20.5).
    var cardCorners: CACornerMask = [.layerMinXMinYCorner, .layerMaxXMinYCorner,
                                     .layerMinXMaxYCorner, .layerMaxXMaxYCorner] {
        didSet { setNeedsLayout() }
    }

    /// Row `row` of `count` as a part of the one card.
    static func cardCorners(row: Int, count: Int) -> CACornerMask {
        var corners: CACornerMask = []
        if row == 0 { corners.formUnion([.layerMinXMinYCorner, .layerMaxXMinYCorner]) }
        if row == count - 1 { corners.formUnion([.layerMinXMaxYCorner, .layerMaxXMaxYCorner]) }
        return corners
    }

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        reorderButton.translatesAutoresizingMaskIntoConstraints = false
        handleSlot.translatesAutoresizingMaskIntoConstraints = false
        handleSlot.addSubview(reorderButton)
        containerView.translatesAutoresizingMaskIntoConstraints = false
        option.translatesAutoresizingMaskIntoConstraints = false
        optionStack.translatesAutoresizingMaskIntoConstraints = false
        optionStack.distribution = .fill
        optionStack.alignment = .center
        optionStack.spacing = 8
        divider.translatesAutoresizingMaskIntoConstraints = false
        divider.isHidden = true
        divider.isAccessibilityElement = false
        contentView.addSubview(divider)
        contentView.addSubview(optionStack)
        containerView.addSubview(option)
        NSLayoutConstraint.activate([
            handleSlot.widthAnchor.constraint(equalToConstant: 24),
            handleSlot.heightAnchor.constraint(equalToConstant: 24),
            reorderButton.topAnchor.constraint(equalTo: handleSlot.topAnchor),
            reorderButton.leadingAnchor.constraint(equalTo: handleSlot.leadingAnchor),
            reorderButton.trailingAnchor.constraint(equalTo: handleSlot.trailingAnchor),
            reorderButton.bottomAnchor.constraint(equalTo: handleSlot.bottomAnchor),
            divider.topAnchor.constraint(equalTo: contentView.topAnchor),
            dividerLeading,
            divider.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            dividerHeight,
            optionStack.topAnchor.constraint(equalTo: divider.bottomAnchor, constant: 8),
            optionStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            optionStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),
            optionStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            // v5: exactly 36; at least 36 here, because the input grows.
            containerView.heightAnchor.constraint(greaterThanOrEqualToConstant: 36),
            option.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 8),
            option.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
            option.topAnchor.constraint(greaterThanOrEqualTo: containerView.topAnchor, constant: 8),
            option.bottomAnchor.constraint(lessThanOrEqualTo: containerView.bottomAnchor, constant: -8),
            option.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -8),
        ])
        let snug = containerView.heightAnchor.constraint(equalToConstant: 36)
        snug.priority = UILayoutPriority(200)
        snug.isActive = true
        reorderButton.isAccessibilityElement = true
        registerForTraitChanges([UITraitDisplayScale.self]) { (self: Self, _: UITraitCollection) in
            self.updateDivider()
        }
    }

    /// One pixel of the screen the row is on, while it shows.
    private func updateDivider() {
        divider.isHidden = !showsDivider
        let scale = traitCollection.displayScale > 0 ? traitCollection.displayScale : UITraitCollection.current.displayScale
        dividerHeight.constant = showsDivider ? 1 / max(scale, 1) : 0
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        // iOS 26's inset-grouped table rounds a section's ends 26 pt, as a corner configuration;
        // the card keeps the style's radius (appearance spec 20.5).
        if #available(iOS 26, *) {
            let radius = { (corner: CACornerMask) -> UICornerRadius in
                .fixed(Double(self.cardCorners.contains(corner) ? self.boxCornerRadius : 0))
            }
            cornerConfiguration = .corners(topLeftRadius: radius(.layerMinXMinYCorner),
                                           topRightRadius: radius(.layerMaxXMinYCorner),
                                           bottomLeftRadius: radius(.layerMinXMaxYCorner),
                                           bottomRightRadius: radius(.layerMaxXMaxYCorner))
        }
        layer.cornerRadius = boxCornerRadius
        layer.maskedCorners = cardCorners
    }

    /// Shows the handle for a non-empty row — untrimmed, so a whitespace-only
    /// row shows one (android-bugs.md #37).
    func setDragHandleVisible(forText text: String) {
        reorderButton.isHidden = text.isEmpty
    }

    /// Labels by 1-based position, as Compose's (plan.md E5).
    func setAccessibility(position: Int) {
        option.accessibilityLabel = CometChatStrings.CreatePoll.a11yPollOption(position)
        reorderButton.accessibilityLabel = CometChatStrings.CreatePoll.a11yDragHandleForOption(position)
        // The SwiftUI form's 0-based identifier.
        option.accessibilityIdentifier = CreatePollAccessibilityID.option(position - 1)
    }
}
