import UIKit
import CometChatSDK
import CometChatCore

/// **The thread header**, in UIKit — the strip above a thread's replies: the parent message as a
/// bubble, the reply count, and the bell that follows the thread. v5's
/// `CometChatThreadedMessageHeader` (renamed — one Kit-wide component name, no alias) with the
/// Android View toolkit's behaviour (`threadheader/ui/CometChatThreadHeader.kt` at fd4ae7b16).
///
/// ```swift
/// let header = CometChatThreadHeader()
///     .set(parentMessage: parent)
///     .set(controller: self)
/// stack.addArrangedSubview(header)
/// ```
///
/// - The parent is drawn with the list's bubble — its templates, style and rules — without the
///   "N replies" row, and answers no touch. A group parent shows its sender's avatar and name.
/// - The count follows every reply — anyone's, yours from any device, every message kind; a deleted
///   reply stays counted. "0 Replies", "1 Reply", "12 Replies".
/// - The bell is **shown by default** (v5 hid it): a screen that puts a bell in its top bar hides
///   this one with `hideThreadSubscriptionButton`. Its outcome is a toast on `controller`.
/// - The strip is at most `maxHeight` (250) tall; a taller parent scrolls inside it. A parent with a
///   link preview gets the card's height on top, up to 60% of the window (ENG-41360).
///
/// Subclass it and override the `open` points to change how it draws; the store decides what.
@objc(CometChatThreadHeader)
@MainActor
open class CometChatThreadHeader: UIView {

    // MARK: - v5's subviews

    /// The parent's column — v5's 8 pt top and bottom margins.
    @objc public lazy var bubbleContainerView: UIStackView = {
        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        return stack
    }()

    /// Scrolls a parent taller than the cap; sized to its content otherwise.
    @objc public lazy var bubbleScrollView: UIScrollView = {
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.showsHorizontalScrollIndicator = false
        scroll.alwaysBounceVertical = false
        scroll.addSubview(bubbleContainerView)
        // The strip is as tall as its parent, up to the cap. This tie to the parent's height must
        // lose to the parent's own compression resistance, which is 750: at 750 or more the strip
        // squeezes a taller parent (the text under a link-preview card collapsed to nothing,
        // ENG-41360); below it, the strip stops at the cap and scrolls. 749 is the highest priority
        // that yields; lower, at 250, it would tie with every default hugging priority on the screen.
        let fit = scroll.heightAnchor.constraint(equalTo: bubbleContainerView.heightAnchor)
        fit.priority = UILayoutPriority(rawValue: UILayoutPriority.defaultHigh.rawValue - 1)
        NSLayoutConstraint.activate([
            bubbleContainerView.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            bubbleContainerView.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            bubbleContainerView.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            bubbleContainerView.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            bubbleContainerView.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            fit,
        ])
        return scroll
    }()

    /// The reply-count bar — v5's 4 / 20 margins and 8 pt spacing: the count, a spacer, the bell.
    @objc public lazy var threadCountContainerView: UIStackView = {
        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.distribution = .fill
        stack.alignment = .center
        stack.spacing = 8
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 4, left: 20, bottom: 4, right: 20)
        let spacer = UIView()
        spacer.setContentHuggingPriority(.defaultLow - 1, for: .horizontal)
        stack.addArrangedSubview(threadCountLabel)
        stack.addArrangedSubview(spacer)
        stack.addArrangedSubview(threadSubscriptionButton)
        return stack
    }()

    /// "N Replies".
    @objc public lazy var threadCountLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.accessibilityTraits = .header
        label.accessibilityIdentifier = "cometchat.threadHeader.replyCount"
        label.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        return label
    }()

    /// The bell — v5's `UIButton(type: .system)`, 24 × 24, with a 44 × 44 hit area.
    @objc public lazy var threadSubscriptionButton: UIButton = {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.imageView?.contentMode = .scaleAspectFit
        button.accessibilityIdentifier = "cometchat.threadHeader.subscription"
        button.addTarget(self, action: #selector(onThreadSubscriptionButtonTapped), for: .touchUpInside)
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 24),
            button.heightAnchor.constraint(equalToConstant: 24),
        ])
        return button
    }()

    /// The parent's scroll view over the bar; a hidden bar takes no space.
    lazy var rootStack: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [bubbleScrollView, threadCountContainerView])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 0
        return stack
    }()

    // MARK: - Configuration (v5's names)

    /// The count's text for one reply. Default "1 Reply" (Android's key).
    @objc public var singleNewMessageText: String = CometChatStrings.threadReplyCount(1)
    /// Kept from v5, where it was never read — and still is not (android-bugs.md TH-V1).
    @objc public var multipleNewMessageText: String = String(CometChatStrings.threadReplyCount(2).dropFirst(2))
    /// The controller the toast and the bubble present from.
    @objc public var controller: UIViewController?
    /// `.standard`: mine on the right, theirs on the left; `.leftAligned`: everything on the left.
    @objc public var messageAlignment: MessageListAlignment = .standard { didSet { setupMessageBubbleView() } }
    /// The parent's receipt off.
    @objc public var hideReceipt: Bool = false { didSet { setupMessageBubbleView() } }
    /// The sender-name row off (v5).
    @objc public var hideBubbleHeader: Bool = false { didSet { setupMessageBubbleView() } }
    /// The parent's bubble style — v5's, defaulting to the message list's. Applied.
    @objc public var messageBubbleStyle: MessageBubbleStyles = CometChatMessageList.style.messageBubbleStyle.makeCopy() {
        didSet { setupMessageBubbleView() }
    }
    /// The strip's cap. Default 250 (v5's). A parent that carries a link preview gets the card's
    /// height on top, up to 60% of the window (``stripCap``).
    @objc public var maxHeight: CGFloat = 250 { didSet { updateHeightCap() } }
    /// The count's text hidden; the bar and the bell stay.
    @objc public var hideReplyCount: Bool = false { didSet { updateUI() } }
    /// The bar hidden — the bell with it (android-bugs.md TH-A16).
    @objc public var hideReplyCountBar: Bool = false { didSet { updateUI() } }
    /// The bell hidden. **Default `false`** — v5 hid it; the bell moved here from the message header.
    @objc public var hideThreadSubscriptionButton: Bool = false { didSet { updateThreadSubscriptionState() } }
    /// `nil`: the list's rule (a group parent shows its avatar, a 1:1 parent does not); `false`:
    /// shown in a 1:1 thread too (the View toolkit's `VISIBLE`, android-bugs.md TH-A6); `true`: hidden.
    public var hideAvatar: Bool? { didSet { setupMessageBubbleView() } }
    /// The parent's reactions hidden, and reaction events ignored.
    @objc public var hideReactions: Bool = false {
        didSet {
            store.hideReaction = hideReactions
            setupMessageBubbleView()
        }
    }
    /// The count shown — set with ``set(count:)``.
    @objc public internal(set) var count: Int = 0
    /// The parent — the View toolkit's `getParentMessage()`.
    @objc public var parentMessage: BaseMessage? { store.parent }

    /// The default style each new header copies — v5's static.
    @objc public static var style = ThreadedMessageHeaderStyle()
    /// This header's style.
    @objc public lazy var style: ThreadedMessageHeaderStyle = CometChatThreadHeader.style.copyStyle() {
        didSet { setupStyle() }
    }
    /// The default time formatter each new header takes — v5's static.
    public static var dateTimeFormatter: (any CometChatDateTimeFormatter)?
    /// The parent's time; `nil` is the device's 12- or 24-hour time.
    public lazy var dateTimeFormatter: (any CometChatDateTimeFormatter)? = CometChatThreadHeader.dateTimeFormatter {
        didSet { setupMessageBubbleView() }
    }

    /// The store behind the strip — replace it with ``set(store:)``.
    public internal(set) var store = CometChatThreadHeaderStore()

    // MARK: - Internals

    var templateMap: [MessageKind: CometChatMessageTemplate] = [:]
    var leftBubbleMargin: UIEdgeInsets?
    var rightBubbleMargin: UIEdgeInsets?
    /// The parent's cell — its content view sits in ``bubbleContainerView``.
    var parentCell: CometChatMessageBubble?
    /// The parent value last drawn.
    var renderedParent: ChatMessage?
    /// What the link-preview card's height was measured for: the parent and the text size.
    struct CardHeightKey: Equatable {
        let parentID: MessageID?
        let category: UIContentSizeCategory
    }
    /// The card's measured height — `systemLayoutSizeFitting` runs on a change of the parent or the
    /// text size, not on every layout pass. Cleared whenever the parent's bubble is rebuilt.
    var cardHeightCache: (key: CardHeightKey, height: CGFloat)?
    /// How many times the card was measured, for tests.
    private(set) var cardHeightMeasurements = 0
    var lastWidth: CGFloat = 0
    let services = MessageBubbleServices()
    var observing = false
    /// Whether ``connect()`` ran without a ``disconnect()`` since.
    var isConnected = false
    lazy var heightCap: NSLayoutConstraint = heightAnchor.constraint(lessThanOrEqualToConstant: maxHeight)
    /// The logged-in user's uid — tests replace it.
    var loggedInUserUID: () -> String? = { CometChat.getLoggedInUser()?.uid }

    // MARK: - Init

    public override init(frame: CGRect) {
        super.init(frame: frame)
        commonInit()
    }

    public init() {
        super.init(frame: .zero)
        commonInit()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        store.toolkit = .uiKit
        buildUI()
        setupStyle()
        setupViewModel()
        updateUI()
        // A new text size changes the card's height, so the strip's cap with it.
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (header: CometChatThreadHeader, _) in
            header.updateHeightCap()
        }
    }

    // MARK: - Override points (v5's)

    /// Wires the store's outputs to the view — observation, the toast, the count.
    @objc open func setupViewModel() {
        observing = true
        observeStore(store)
    }

    /// A window connects the header; leaving it disconnects.
    open override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow != nil {
            connect()
            setupThreadCountIndicator()
            setupStyle()
            updateUI()
        } else {
            disconnect()
        }
    }

    /// Applies the 13 style fields, each unset one from the theme.
    @objc open func setupStyle() {
        let theme = CometChatUIKitTheme.shared
        backgroundColor = style.backgroundColor ?? theme.background3
        layer.borderWidth = style.borderWith
        layer.borderColor = (style.borderColor ?? .clear).resolvedColor(with: traitCollection).cgColor
        layer.cornerRadius = style.cornerRadius
        clipsToBounds = style.cornerRadius > 0
        bubbleScrollView.backgroundColor = style.bubbleContainerBackgroundColor ?? .clear
        bubbleScrollView.layer.borderWidth = style.bubbleContainerBorderWidth
        bubbleScrollView.layer.borderColor = (style.bubbleContainerBorderColor ?? .clear)
            .resolvedColor(with: traitCollection).cgColor
        bubbleScrollView.layer.cornerRadius = style.bubbleContainerCornerRadius
        threadCountContainerView.backgroundColor = style.dividerTintColor ?? theme.extendedPrimary100
        threadCountLabel.textColor = style.countTextColor ?? theme.textSecondary
        threadCountLabel.font = style.countTextFont ?? theme.bodyRegular
        renderThreadSubscription(isSubscribed: store.state.threadSubscribed)
    }

    /// The scroll view over the bar, capped at ``maxHeight`` — v5's constraints, with the bar
    /// collapsing when hidden.
    @objc open func buildUI() {
        translatesAutoresizingMaskIntoConstraints = false
        addSubview(rootStack)
        NSLayoutConstraint.activate([
            rootStack.topAnchor.constraint(equalTo: topAnchor),
            rootStack.leadingAnchor.constraint(equalTo: leadingAnchor),
            rootStack.trailingAnchor.constraint(equalTo: trailingAnchor),
            rootStack.bottomAnchor.constraint(equalTo: bottomAnchor),
            heightCap,
        ])
    }

    /// Builds the parent's cell through the list's bubble configurator, the thread row suppressed.
    @objc open func setupMessageBubbleView() {
        cardHeightCache = nil
        guard let parent = store.state.parent else {
            bubbleContainerView.arrangedSubviews.forEach { $0.removeFromSuperview() }
            parentCell = nil
            renderedParent = nil
            return
        }
        let cell = CometChatMessageBubble(style: .default, reuseIdentifier: nil)
        cell.frame = CGRect(x: 0, y: 0, width: currentWidth, height: 120)
        MessageBubbleConfigurator(bubbleContext()).configure(cell, with: parent)
        bubbleContainerView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        bubbleContainerView.addArrangedSubview(cell.contentView)
        parentCell = cell
        renderedParent = parent
        updateHeightCap()
    }

    /// The strip's cap for the parent on screen. The link-preview card sits above the message text
    /// and is about as tall as the whole cap, so under a plain ``maxHeight`` the text would start
    /// below the fold and only the card would show (ENG-41360). A parent with a preview therefore
    /// gets the card's height on top of ``maxHeight`` — never more than 60% of the window (on an
    /// iPhone SE that is 400 pt: the card, then the text's three lines, with the replies keeping the
    /// rest), and never less than ``maxHeight``. What does not fit scrolls.
    var stripCap: CGFloat {
        let card = previewCardHeight
        guard card > 0 else { return maxHeight }
        // The window's own height, not the screen's: a split view or Slide Over window is shorter.
        // Without a window there is nothing to bound by; `didMoveToWindow` recomputes the cap.
        guard let window else { return maxHeight }
        return max(maxHeight, min(maxHeight + card, window.bounds.height * Self.previewStripShare))
    }

    /// The most of the window a parent with a link preview may take, as a share of its height.
    ///
    /// Why 60%, measured on an iPhone SE (667 pt): the header holds the strip and the 32 pt reply
    /// count bar. Half the window is 333 pt, which leaves the strip 301 pt — less than the 338 pt
    /// the card, the bubble's insets and the strip's margins take above the text, so the text's first
    /// line sits under the fold and the reader again sees only the card. 60% is 400 pt: a 368 pt
    /// strip, the card and then the text's first line, with the rest scrolling, and the replies keep
    /// the 267 pt below. Taller screens leave more of both. It never goes below ``maxHeight``.
    static let previewStripShare: CGFloat = 0.6

    /// The height of the parent's link-preview card at its fixed width, `0` without one.
    private var previewCardHeight: CGFloat {
        guard let bubble = parentCell?.builtInContent as? TextBubbleView, !bubble.previewCard.isHidden else { return 0 }
        let key = CardHeightKey(parentID: renderedParent?.id, category: traitCollection.preferredContentSizeCategory)
        if let cached = cardHeightCache, cached.key == key { return cached.height }
        cardHeightMeasurements += 1
        let height = bubble.previewCard.systemLayoutSizeFitting(
            CGSize(width: TextBubbleMetrics.linkPreviewCardWidth, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        cardHeightCache = (key, height)
        return height
    }

    func updateHeightCap() {
        let cap = stripCap
        if heightCap.constant != cap { heightCap.constant = cap }
    }

    /// The count, from the store.
    @objc open func setupThreadCountIndicator() {
        set(count: store.state.replyCount)
    }

    /// Shows the bell when the gate allows it and it is not hidden, then draws its state.
    @objc open func updateThreadSubscriptionState() {
        threadSubscriptionButton.isHidden = !(store.state.isSubscriptionAvailable && !hideThreadSubscriptionButton)
        renderThreadSubscription(isSubscribed: store.state.threadSubscribed)
    }

    /// The bell's glyph, tint and label — v5's `bell` / `bell.slash` and tints; Android's
    /// action-labelled keys.
    @objc open func renderThreadSubscription(isSubscribed: Bool) {
        let theme = CometChatUIKitTheme.shared
        threadSubscriptionButton.setImage(
            UIImage(systemName: isSubscribed ? "bell.slash" : "bell")?.withRenderingMode(.alwaysTemplate), for: .normal)
        threadSubscriptionButton.tintColor = isSubscribed
            ? (style.subscriptionSelectedTintColor ?? theme.iconTintHighlight)
            : (style.subscriptionTintColor ?? theme.iconTintPrimary)
        threadSubscriptionButton.accessibilityLabel = isSubscribed ? CometChatStrings.threadMute
                                                                   : CometChatStrings.threadUnmute
    }

    /// The bell's tap: the store's toggle — no local flip and no disabled state (android-bugs.md
    /// TH-A17); the bell follows the thread's event.
    @objc open func onThreadSubscriptionButtonTapped() {
        store.toggleThreadSubscription()
    }

    /// Starts listening — the View toolkit's `onAttachedToWindow`.
    @objc open func connect() {
        isConnected = true
        store.addListener()
        store.addLocalEventListeners()
    }

    /// Stops listening — the View toolkit's `onDetachedFromWindow`.
    @objc open func disconnect() {
        isConnected = false
        store.removeListener()
    }

    // MARK: - Rendering

    func updateUI() {
        threadCountLabel.isHidden = hideReplyCount
        threadCountContainerView.isHidden = hideReplyCountBar
        updateThreadSubscriptionState()
    }

    /// Bridges `@Observable` into UIKit — re-armed after every change.
    func observeStore(_ observed: CometChatThreadHeaderStore) {
        guard observing, observed === store else { return }
        withObservationTracking {
            _ = observed.state
            _ = observed.toast
        } onChange: { [weak self, weak observed] in
            Task { @MainActor in
                guard let self, let observed else { return }
                self.render()
                self.observeStore(observed)
            }
        }
    }

    /// Everything the store publishes, drawn.
    func render() {
        if store.state.parent != renderedParent { setupMessageBubbleView() }
        setupThreadCountIndicator()
        updateThreadSubscriptionState()
        if let toast = store.toast {
            CometChatToast.show(toast, on: controller)
            store.clearToast()
        }
    }

    var currentWidth: CGFloat { bounds.width > 0 ? bounds.width : (window?.bounds.width ?? UIScreen.main.bounds.width) }

    open override func didMoveToWindow() {
        super.didMoveToWindow()
        updateHeightCap()
    }

    open override func layoutSubviews() {
        // A rotation or a window resize changes the share of the window the strip may take.
        updateHeightCap()
        super.layoutSubviews()
        if bounds.width > 0, bounds.width != lastWidth {
            lastWidth = bounds.width
            if parentCell != nil { setupMessageBubbleView() }
        }
    }

    open override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) == true { setupStyle() }
    }

    /// The bell's 44 × 44 hit area around its 24 pt box (the message header's rule).
    var bellHitFrame: CGRect? {
        guard !threadSubscriptionButton.isHidden, !threadCountContainerView.isHidden,
              threadSubscriptionButton.window != nil || threadSubscriptionButton.superview != nil else { return nil }
        return threadSubscriptionButton.convert(threadSubscriptionButton.bounds, to: self).insetBy(dx: -10, dy: -10)
    }

    open override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        super.point(inside: point, with: event) || (bellHitFrame?.contains(point) ?? false)
    }

    open override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if let frame = bellHitFrame, frame.contains(point), isUserInteractionEnabled, !isHidden, alpha > 0.01 {
            return threadSubscriptionButton
        }
        return super.hitTest(point, with: event)
    }

    // MARK: - The bubble's context

    /// The list's bubble machinery with the header's values: its templates, v5's `messageBubbleStyle`,
    /// its alignment and avatar rules, the thread row suppressed, no gestures.
    func bubbleContext() -> BubbleContext {
        let listStyle = CometChatMessageList.style.makeCopy()
        listStyle.messageBubbleStyle = messageBubbleStyle
        let me = loggedInUserUID()
        let alignment = messageAlignment
        let hideAvatar = hideAvatar
        let hideBubbleHeader = hideBubbleHeader
        let width = currentWidth
        let store = store
        let formatter = dateTimeFormatter
        let left = leftBubbleMargin, right = rightBubbleMargin
        var context = BubbleContext(
            templates: templateMap, style: listStyle, theme: CometChatUIKitTheme.shared,
            alignment: { message in
                if message.kind.isCentred { return .center }
                if alignment == .leftAligned { return .left }
                return message.sender.id == me ? .right : .left
            },
            maxBubbleWidth: max((width - 2 * 16) / 1.2, 120),
            hostController: { [weak self] in self?.controller },
            presenter: { [weak self] in self?.controller },
            services: services,
            sdkMessage: { message in store.parent?.id == message.id ? store.parent : nil },
            timeText: { Self.timeText(for: $0, formatter: formatter) })
        context.showsAvatar = { message, side in
            guard side == .left else { return false }
            switch hideAvatar {
            case nil: return message.isGroupMessage
            case false?: return true
            case true?: return false
            }
        }
        context.showsSenderName = { message, side in !hideBubbleHeader && side == .left && message.isGroupMessage }
        context.hideReceipts = hideReceipt
        context.hideReactions = hideReactions
        context.hideThreadView = true
        context.currentUserID = me
        context.bubbleMargins = { side in
            guard let insets = side == .right ? right : left else { return nil }
            return BubbleMargins(top: insets.top, bottom: insets.bottom, left: insets.left, right: insets.right)
        }
        context.interactions = nil
        return context
    }

    /// `dateTimeFormatter.time`, else the device's 12- or 24-hour time.
    static func timeText(for message: ChatMessage, formatter: (any CometChatDateTimeFormatter)?) -> String {
        if let custom = formatter?.time(message.sentAt) { return custom }
        let f = DateFormatter()
        f.locale = .current
        f.dateFormat = DateFormatter.dateFormat(fromTemplate: "jmm", options: 0, locale: .current) ?? "h:mm a"
        return f.string(from: message.sentAt)
    }
}
