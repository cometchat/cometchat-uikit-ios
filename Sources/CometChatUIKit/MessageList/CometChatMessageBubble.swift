import UIKit
import CometChatSDK
import CometChatCore

/// **One message row** — v5's `CometChatMessageBubble` (`Components/Shared/Views/Message Bubble/
/// CometChatMessageBubble.swift` at origin/master-v5), kept by name with its public subviews, which
/// customers reach into (CometChatUIKit.md §4). One cell class for every kind: the list configures
/// each slot per row from the template, else the built-in view (plan §5 rule 4).
///
///     contentView
///     ├─ highlightOverlay                     the jump highlight
///     └─ containerStackView  p1 / p4           leadingSpacer · leadingView · middleStackView · trailingSpacer
///        middleStackView                        headerView · bubbleStackView · aiCopy · footerView · viewReplyView
///        bubbleStackView                        replayView · messageContentView · statusInfoView · bottomView
///
/// `prepareForReuse` clears every slot view, the highlight and the avatar's in-flight load — a cell
/// keeps its subviews, and the wrong face must never appear beside the wrong name (traps.md).
@objc(CometChatMessageBubble)
@MainActor
open class CometChatMessageBubble: UITableViewCell {

    /// v5's reuse identifier.
    @objc public static let identifier = "CometChatMessageBubble"

    // MARK: - v5's public subviews

    public let containerStackView = UIStackView()
    public let headerView = UIView()
    public let middleStackView = UIStackView()
    /// Holds the reply, content, status and bottom regions — the bubble itself.
    public let bubbleStackView = UIStackView()
    public let highlightOverlay = UIView()
    /// The reply slot — v5's spelling.
    public let replayView = UIView()
    public let messageContentView = UIView()
    public let statusInfoView = UIView()
    public let bottomView = UIView()
    public let footerView = UIView()
    /// The thread indicator's slot.
    public let viewReplyView = UIView()
    public let leadingView = UIStackView()
    public let avatarContainerView = UIStackView()
    /// The template's leading slot — Android's `leading_view` container holds either the avatar or the
    /// custom view, never both (`CometChatMessageBubble.kt:1151-1171`).
    public let leadingSlotView = UIView()
    public let leadingSpacer = UIView()
    public let trailingSpacer = UIView()
    /// The AI reply's copy button, outside the bubble (bubbles.md §4.15).
    public let aiCopyView = UIView()
    /// The whole-row replacement, when a template's `bubbleView` answers.
    public private(set) var customBubbleView: UIView?

    /// The message this row draws, as the SDK holds it.
    @objc public internal(set) var message: BaseMessage?
    /// The row's value.
    public internal(set) var chatMessage: ChatMessage?
    /// The side the row sits on.
    @objc public internal(set) var alignment: MessageBubbleAlignment = .right
    /// The side the row's **colours** come from, when it is not the side it sits on — the pinned
    /// messages list puts an own message on the left in the outgoing colours
    /// (plans/ios-uikit-v6-pinnedmessages gaps G3). `nil`, the message list's case, is ``alignment``.
    public internal(set) var colourAlignment: MessageBubbleAlignment?

    let avatar = MessageAvatarView()
    /// The last ``hide(avatar:)``, so ``set(leadingView:)`` cannot bring a hidden column back.
    private var avatarHidden = false
    private var bubbleWidthCap: NSLayoutConstraint?
    private lazy var centreSpacers = leadingSpacer.widthAnchor.constraint(equalTo: trailingSpacer.widthAnchor)
    private var bubbleFixedWidth: NSLayoutConstraint?
    /// The built-in content view kept across binds of the same kind.
    var builtInContent: (UIView & MessageBubbleContent)?
    var builtInStatus: MessageStatusInfoView?

    // Gestures
    private var pressAnimation: UILongPressGestureRecognizer!
    private var pressAction: UILongPressGestureRecognizer!
    private var swipe: UISwipeGestureRecognizer?
    var onLongPressGestureRecognized: (() -> Void)?
    private var onSwipeReply: ((BaseMessage?) -> Void)?
    var onTap: (() -> Void)?

    // MARK: - Init

    public override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        buildUI()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        buildUI()
    }

    /// **Override point** — builds the row's hierarchy. v5 `buildUI()` (`:178-221`).
    @objc open func buildUI() {
        backgroundColor = .clear
        selectionStyle = .none
        highlightOverlay.isUserInteractionEnabled = false
        highlightOverlay.backgroundColor = .clear
        contentView.cometChatEmbed(highlightOverlay)

        containerStackView.axis = .horizontal
        containerStackView.alignment = .bottom
        containerStackView.distribution = .fill
        let p = MessageListMetrics.self
        // Each row p1 top and bottom, p4 at the sides (`:192-201`).
        contentView.cometChatEmbed(containerStackView, insets: UIEdgeInsets(top: p.p1, left: p.p4, bottom: p.p1, right: p.p4))

        middleStackView.axis = .vertical
        middleStackView.alignment = .leading
        middleStackView.spacing = 0
        bubbleStackView.axis = .vertical
        bubbleStackView.alignment = .fill
        bubbleStackView.spacing = 0
        bubbleStackView.clipsToBounds = true

        leadingView.axis = .vertical
        leadingView.alignment = .leading
        avatarContainerView.addArrangedSubview(avatar)
        avatar.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            avatar.widthAnchor.constraint(equalToConstant: MessageListMetrics.avatarSize),
            avatar.heightAnchor.constraint(equalToConstant: MessageListMetrics.avatarSize),
        ])
        leadingView.addArrangedSubview(avatarContainerView)
        leadingSlotView.isHidden = true
        leadingView.addArrangedSubview(leadingSlotView)

        containerStackView.addArrangedSubview(leadingSpacer)
        containerStackView.addArrangedSubview(leadingView)
        containerStackView.addArrangedSubview(middleStackView)
        containerStackView.addArrangedSubview(trailingSpacer)
        leadingSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        trailingSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        middleStackView.setContentHuggingPriority(.required, for: .horizontal)

        middleStackView.addArrangedSubview(headerView)
        middleStackView.addArrangedSubview(bubbleStackView)
        middleStackView.addArrangedSubview(aiCopyView)
        middleStackView.addArrangedSubview(footerView)
        middleStackView.addArrangedSubview(viewReplyView)
        // The reactions sit 6 over the bubble's edge (`MessageList + Reactions.swift:74-75`).
        middleStackView.setCustomSpacing(-6, after: bubbleStackView)

        bubbleStackView.addArrangedSubview(replayView)
        bubbleStackView.addArrangedSubview(messageContentView)
        bubbleStackView.addArrangedSubview(statusInfoView)
        bubbleStackView.addArrangedSubview(bottomView)

        // The long press: 0.2 s shrinks the bubble, 0.3 s opens the menu with a light haptic
        // (`:147-173`, `:203-210`).
        pressAnimation = UILongPressGestureRecognizer(target: self, action: #selector(pressChanged(_:)))
        pressAnimation.minimumPressDuration = 0.2
        pressAnimation.delegate = self
        pressAnimation.cancelsTouchesInView = false
        bubbleStackView.addGestureRecognizer(pressAnimation)
        pressAction = UILongPressGestureRecognizer(target: self, action: #selector(pressed(_:)))
        pressAction.minimumPressDuration = 0.3
        pressAction.delegate = self
        bubbleStackView.addGestureRecognizer(pressAction)
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        bubbleStackView.addGestureRecognizer(tap)
        resetSlots()
    }

    /// Caps the bubble column at `width` — the list's width ÷ 1.2; `fixed` holds it at exactly that
    /// (a disapproved message, Kotlin's 260 / 240).
    func set(maxBubbleWidth width: CGFloat, fixed: CGFloat? = nil) {
        if bubbleWidthCap == nil {
            bubbleWidthCap = middleStackView.widthAnchor.constraint(lessThanOrEqualToConstant: width)
            bubbleWidthCap?.isActive = true
        }
        bubbleWidthCap?.constant = width
        bubbleFixedWidth?.isActive = false
        bubbleFixedWidth = nil
        if let fixed {
            bubbleFixedWidth = bubbleStackView.widthAnchor.constraint(equalToConstant: min(fixed, width))
            bubbleFixedWidth?.priority = .defaultHigh
            bubbleFixedWidth?.isActive = true
        }
    }

    // MARK: - v5's setters

    /// v5 `set(bubbleAlignment:)` (`:223-250`).
    @objc public func set(bubbleAlignment: MessageBubbleAlignment) {
        alignment = bubbleAlignment
        switch bubbleAlignment {
        case .left:
            leadingSpacer.isHidden = true
            trailingSpacer.isHidden = false
            middleStackView.alignment = .leading
            leadingView.isHidden = false
        case .right:
            leadingSpacer.isHidden = false
            trailingSpacer.isHidden = true
            middleStackView.alignment = .trailing
            leadingView.isHidden = true
        case .center:
            leadingSpacer.isHidden = false
            trailingSpacer.isHidden = false
            middleStackView.alignment = .center
            leadingView.isHidden = true
        }
        centreSpacers.isActive = bubbleAlignment == .center
    }

    /// v5 `hide(avatar:)` (`:257-261`): the avatar goes and so does the gap after it. With a template's
    /// leading view installed the whole column still goes, as Kotlin's bind hides `leading_view` for
    /// `avatarVisibility == GONE` before it ever looks at the slot (`CometChatMessageBubble.kt:645-653`).
    @discardableResult
    @objc public func hide(avatar hidden: Bool) -> Self {
        avatarHidden = hidden
        containerStackView.setCustomSpacing(hidden ? 0 : MessageListMetrics.p2, after: leadingView)
        avatarContainerView.isHidden = hidden || !leadingSlotView.isHidden
        leadingView.isHidden = hidden || alignment != .left
        return self
    }

    @discardableResult
    @objc public func hide(headerView hidden: Bool) -> Self {
        headerView.isHidden = hidden
        return self
    }

    @discardableResult
    @objc public func hide(footerView hidden: Bool) -> Self {
        footerView.isHidden = hidden
        return self
    }

    @discardableResult
    @objc public func set(headerView view: UIView?) -> Self { install(view, in: headerView) }

    @discardableResult
    @objc public func set(footerView view: UIView?) -> Self { install(view, in: footerView) }

    @discardableResult
    @objc public func set(contentView view: UIView?) -> Self { install(view, in: messageContentView) }

    @discardableResult
    @objc public func set(bottomView view: UIView?) -> Self { install(view, in: bottomView) }

    @discardableResult
    @objc public func set(statusInfoView view: UIView?) -> Self { install(view, in: statusInfoView) }

    @discardableResult
    @objc public func set(viewReply view: UIView?) -> Self { install(view, in: viewReplyView) }

    @discardableResult
    @objc public func set(replyView view: UIView?) -> Self { install(view, in: replayView) }

    /// The template's leading slot — Kotlin `setLeadingView` (`CometChatMessageBubble.kt:1193-1196`):
    /// the view takes the leading container and the avatar is not drawn.
    @discardableResult
    @objc public func set(leadingView view: UIView?) -> Self {
        install(view, in: leadingSlotView)
        avatarContainerView.isHidden = avatarHidden || view != nil
        return self
    }

    /// The whole row — v5 `set(bubbleView:)` (`:286-297`): every other region goes.
    @discardableResult
    @objc public func set(bubbleView view: UIView?) -> Self {
        customBubbleView?.removeFromSuperview()
        customBubbleView = view
        guard let view else {
            containerStackView.isHidden = false
            return self
        }
        containerStackView.isHidden = true
        let p = MessageListMetrics.self
        contentView.cometChatEmbed(view, insets: UIEdgeInsets(top: p.p1, left: p.p4, bottom: p.p1, right: p.p4))
        return self
    }

    /// v5 `onLongPressGestureRecognised(gesture:)`.
    @discardableResult
    public func onLongPressGestureRecognised(gesture: @escaping () -> Void) -> Self {
        onLongPressGestureRecognized = gesture
        return self
    }

    /// v5 `onSwipeReplyDetected(_:)`.
    @discardableResult
    public func onSwipeReplyDetected(_ handler: @escaping (BaseMessage?) -> Void) -> Self {
        onSwipeReply = handler
        return self
    }

    /// Puts `view` alone in `container`, and shows the container only when there is one.
    @discardableResult
    private func install(_ view: UIView?, in container: UIView) -> Self {
        container.subviews.forEach { if $0 !== view { $0.removeFromSuperview() } }
        guard let view else {
            container.isHidden = true
            return self
        }
        if view.superview !== container { container.cometChatEmbed(view) }
        container.isHidden = false
        return self
    }

    /// The bubble's own margins inside the row — Kotlin `applyBubbleMargins`
    /// (`MessageAdapter.kt:1374-1381`): each side with a value other than `-1` is applied, and the
    /// row's own padding (v5's p1 / p4 embed above) stays, so these **add** to it. A centred row takes
    /// none (`MessageAdapter.kt:1358`).
    func apply(bubbleMargins margins: BubbleMargins?) {
        guard let margins, alignment != .center else {
            containerStackView.isLayoutMarginsRelativeArrangement = false
            containerStackView.layoutMargins = .zero
            return
        }
        containerStackView.isLayoutMarginsRelativeArrangement = true
        containerStackView.layoutMargins = UIEdgeInsets(
            top: max(margins.top, 0), left: max(margins.left, 0),
            bottom: max(margins.bottom, 0), right: max(margins.right, 0))
    }

    // MARK: - Bubble chrome

    func applyBubbleChrome(background: UIColor, cornerRadius: CGFloat, borderWidth: CGFloat, borderColor: UIColor) {
        bubbleStackView.backgroundColor = background
        bubbleStackView.layer.cornerRadius = cornerRadius
        bubbleStackView.layer.borderWidth = borderWidth
        bubbleStackView.layer.borderColor = borderColor.resolvedColor(with: traitCollection).cgColor
    }

    /// The jump highlight's colour, `nil` to clear (Kotlin `setHighlightedMessage`).
    func setHighlight(_ color: UIColor?) {
        highlightOverlay.backgroundColor = color ?? .clear
    }

    // MARK: - Swipe to reply

    /// v5's right swipe (`:510-545`), installed only when the list says the row may be replied to.
    func setSwipeToReply(enabled: Bool) {
        if let swipe { bubbleStackView.removeGestureRecognizer(swipe) }
        swipe = nil
        guard enabled else { return }
        let g = UISwipeGestureRecognizer(target: self, action: #selector(swiped(_:)))
        g.direction = .right
        // The delegate so the swipe recognises beside the row's other gestures, and so a scrub strip
        // under it can ask it to fail first (``BubbleSeekGestures``; L281 deviation).
        g.delegate = self
        bubbleStackView.addGestureRecognizer(g)
        swipe = g
    }

    @objc private func swiped(_ g: UISwipeGestureRecognizer) {
        guard g.state == .ended else { return }
        UIView.animate(withDuration: 0.15, animations: {
            self.bubbleStackView.transform = CGAffineTransform(translationX: 15, y: 0)
        }, completion: { _ in
            UIView.animate(withDuration: 0.15) { self.bubbleStackView.transform = .identity }
        })
        onSwipeReply?(message)
    }

    var swipeToReplyInstalled: Bool { swipe != nil }

    // MARK: - Long press

    @objc private func pressChanged(_ g: UILongPressGestureRecognizer) {
        guard onLongPressGestureRecognized != nil else { return }
        let shrink = g.state == .began || g.state == .changed
        UIView.animate(withDuration: 0.1) {
            self.bubbleStackView.transform = shrink ? CGAffineTransform(scaleX: 0.95, y: 0.95) : .identity
        }
    }

    @objc private func pressed(_ g: UILongPressGestureRecognizer) {
        guard g.state == .began, let action = onLongPressGestureRecognized else { return }
        let haptic = UIImpactFeedbackGenerator(style: .light)
        haptic.impactOccurred()
        action()
    }

    @objc private func tapped() { onTap?() }

    /// Hides the bubble and the reactions row under it while the long-press menu shows its copy of
    /// the bubble (ENG-57992), and shows them again. Hidden at alpha 0, so VoiceOver skips them too.
    func setMenuSourceHidden(_ hidden: Bool) {
        bubbleStackView.alpha = hidden ? 0 : 1
        footerView.alpha = hidden ? 0 : 1
    }

    /// Every touch reaches the row's long press, tap and swipe, wherever on the bubble it lands —
    /// the audio bubble's waveform and a card's seek track included. The Kotlin toolkit's audio
    /// widgets eat their own touches and leave the options menu unreachable from either strip; iOS
    /// does not copy that, and a strip that seeks instead asks these recognisers to fail first
    /// (``BubbleSeekGestures``; android-bugs.md L281, owner's decision 2026-10-01). So there is no
    /// `gestureRecognizer(_:shouldReceive:)` here: the inherited `true` is the behaviour.
    open override func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                                         shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    // MARK: - Reuse

    open override func prepareForReuse() {
        super.prepareForReuse()
        colourAlignment = nil
        resetSlots()
    }

    /// Clears every slot, the highlight and the avatar's in-flight load.
    func resetSlots() {
        for container in [headerView, replayView, statusInfoView, bottomView, footerView, viewReplyView,
                          aiCopyView, leadingSlotView] {
            container.subviews.forEach { $0.removeFromSuperview() }
            container.isHidden = true
        }
        // The content keeps its built-in view for the next bind of the same kind; a template's goes.
        messageContentView.subviews.forEach { if $0 !== builtInContent { $0.removeFromSuperview() } }
        set(bubbleView: nil)
        setHighlight(nil)
        avatar.reset()
        avatarContainerView.alpha = 1
        avatarContainerView.isHidden = false
        apply(bubbleMargins: nil)
        bubbleStackView.transform = .identity
        // A row reused while the menu is up is another message's: it is never left hidden.
        setMenuSourceHidden(false)
        onLongPressGestureRecognized = nil
        onSwipeReply = nil
        onTap = nil
        setSwipeToReply(enabled: false)
        message = nil
        chatMessage = nil
        bubbleFixedWidth?.isActive = false
        bubbleFixedWidth = nil
        accessibilityElements = nil
    }
}
